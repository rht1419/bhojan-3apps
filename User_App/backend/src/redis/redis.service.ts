import { Injectable, OnModuleInit, OnModuleDestroy, Logger } from '@nestjs/common';
import { ConfigService } from '@nestjs/config';
import Redis from 'ioredis';

@Injectable()
export class RedisService implements OnModuleInit, OnModuleDestroy {
  private client: Redis | null = null;
  private readonly logger = new Logger(RedisService.name);
  private isAvailable = false;
  private hasLoggedUnavailable = false;
  private readonly memoryStore = new Map<string, { value: string; expiresAt: number | null }>();

  constructor(private config: ConfigService) {}

  async onModuleInit() {
    const redisUrl = this.config.getOrThrow<string>('REDIS_URL');
    this.client = new Redis(redisUrl, {
      lazyConnect: true,
      enableOfflineQueue: false,
      maxRetriesPerRequest: 1,
      retryStrategy: () => null,
    });

    this.client.on('error', (err) => {
      this.isAvailable = false;
      this.logger.warn(`Redis unavailable: ${err.message}`);
    });

    try {
      await this.client.connect();
      this.isAvailable = true;
      this.logger.log('Redis connected');
    } catch (err) {
      this.isAvailable = false;
      const message = err instanceof Error ? err.message : 'Unknown Redis error';
      this.logger.warn(`Redis not connected, falling back without cache: ${message}`);
    }
  }

  async onModuleDestroy() {
    if (this.client) {
      await this.client.quit();
    }
  }

  private canUseRedis(): boolean {
    const ready = this.client !== null && this.isAvailable;
    if (!ready && !this.hasLoggedUnavailable) {
      this.hasLoggedUnavailable = true;
      this.logger.warn('Skipping Redis operations because Redis is unavailable');
    }
    return ready;
  }

  private purgeExpiredMemoryKey(key: string): void {
    const entry = this.memoryStore.get(key);
    if (!entry) return;
    if (entry.expiresAt !== null && entry.expiresAt <= Date.now()) {
      this.memoryStore.delete(key);
    }
  }

  private setMemoryValue(key: string, value: string, ttlSeconds?: number): void {
    const expiresAt = ttlSeconds ? Date.now() + ttlSeconds * 1000 : null;
    this.memoryStore.set(key, { value, expiresAt });
  }

  private getMemoryValue(key: string): string | null {
    this.purgeExpiredMemoryKey(key);
    return this.memoryStore.get(key)?.value ?? null;
  }

  private delMemoryKeys(...keys: string[]): void {
    for (const key of keys) this.memoryStore.delete(key);
  }

  private ttlMemoryValue(key: string): number {
    this.purgeExpiredMemoryKey(key);
    const entry = this.memoryStore.get(key);
    if (!entry) return -2;
    if (entry.expiresAt === null) return -1;
    return Math.max(0, Math.ceil((entry.expiresAt - Date.now()) / 1000));
  }

  private matchPattern(pattern: string, key: string): boolean {
    const escaped = pattern.replace(/[.+?^${}()|[\]\\]/g, '\\$&');
    const regex = new RegExp(`^${escaped.replace(/\*/g, '.*')}$`);
    return regex.test(key);
  }

  async set(key: string, value: string, ttlSeconds?: number): Promise<void> {
    if (!this.canUseRedis()) {
      this.setMemoryValue(key, value, ttlSeconds);
      return;
    }
    if (ttlSeconds) {
      await this.client!.set(key, value, 'EX', ttlSeconds);
    } else {
      await this.client!.set(key, value);
    }
  }

  async get(key: string): Promise<string | null> {
    if (!this.canUseRedis()) return this.getMemoryValue(key);
    return this.client!.get(key);
  }

  async del(...keys: string[]): Promise<void> {
    if (!this.canUseRedis()) {
      this.delMemoryKeys(...keys);
      return;
    }
    if (keys.length) await this.client!.del(...keys);
  }

  async incr(key: string): Promise<number> {
    if (!this.canUseRedis()) {
      const currentRaw = this.getMemoryValue(key) ?? '0';
      const current = Number.parseInt(currentRaw, 10);
      const next = Number.isNaN(current) ? 1 : current + 1;
      const ttl = this.ttlMemoryValue(key);
      if (ttl > 0) {
        this.setMemoryValue(key, String(next), ttl);
      } else {
        this.setMemoryValue(key, String(next));
      }
      return next;
    }
    return this.client!.incr(key);
  }

  async expire(key: string, ttlSeconds: number): Promise<void> {
    if (!this.canUseRedis()) {
      const value = this.getMemoryValue(key);
      if (value !== null) this.setMemoryValue(key, value, ttlSeconds);
      return;
    }
    await this.client!.expire(key, ttlSeconds);
  }

  async ttl(key: string): Promise<number> {
    if (!this.canUseRedis()) return this.ttlMemoryValue(key);
    return this.client!.ttl(key);
  }

  async exists(key: string): Promise<boolean> {
    if (!this.canUseRedis()) return this.getMemoryValue(key) !== null;
    return (await this.client!.exists(key)) === 1;
  }

  async keys(pattern: string): Promise<string[]> {
    if (!this.canUseRedis()) {
      const keys = Array.from(this.memoryStore.keys());
      return keys.filter((key) => {
        this.purgeExpiredMemoryKey(key);
        return this.memoryStore.has(key) && this.matchPattern(pattern, key);
      });
    }
    return this.client!.keys(pattern);
  }

  /** Vendor list cache (EP-97): `site_vendors:{tenantId}:{siteId}`; legacy `site_vendors:{siteId}`. */
  async delSiteVendorList(siteId: string): Promise<void> {
    await this.del(`site_vendors:${siteId}`);
    const keys = await this.keys(`site_vendors:*:${siteId}`);
    if (keys.length) await this.del(...keys);
  }
}
