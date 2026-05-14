import { Module } from '@nestjs/common';
import { RatingsController } from './controllers/ratings.controller.js';
import { VendorRatingsController } from './controllers/vendor-ratings.controller.js';
import { RatingsService } from './services/ratings.service.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RedisModule } from '../redis/redis.module.js';

@Module({
    imports: [PrismaModule, RedisModule],
    controllers: [RatingsController, VendorRatingsController],
    providers: [RatingsService],
    exports: [RatingsService],
})
export class RatingsModule { }
