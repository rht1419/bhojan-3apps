import { Injectable, NestInterceptor, ExecutionContext, CallHandler } from '@nestjs/common';
import { Observable } from 'rxjs';
import { map } from 'rxjs/operators';
import type { Request } from 'express';

@Injectable()
export class ResponseInterceptor implements NestInterceptor {
  intercept(ctx: ExecutionContext, next: CallHandler): Observable<unknown> {
    const req = ctx.switchToHttp().getRequest<Request>();
    const path = req.url?.split('?')[0] ?? '';
    if (path === '/api/docs' || path.startsWith('/api/docs/')) {
      return next.handle();
    }

    return next.handle().pipe(
      map((data) => {
        const res = ctx.switchToHttp().getResponse<{ headersSent?: boolean }>();
        if (res.headersSent) return data;
        // Already wrapped (e.g. logout returns { success, message } directly)
        if (data && typeof data === 'object' && 'success' in data) return data;
        return { success: true, data };
      }),
    );
  }
}
