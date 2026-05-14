import {
  Body,
  Controller,
  Get,
  Headers,
  HttpCode,
  HttpException,
  HttpStatus,
  Ip,
  Post,
  Query,
  Req,
  Res,
} from '@nestjs/common';
import type { Request, Response } from 'express';
import { SsoService } from '../services/sso.service.js';
import { InitiateSsoDto } from '../dto/initiate-sso.dto.js';
import { SsoWebhookDto } from '../dto/sso-webhook.dto.js';

@Controller('sso')
export class SsoController {
  constructor(private readonly sso: SsoService) {}

  @Post('init')
  @HttpCode(HttpStatus.OK)
  initiateSso(@Body() dto: InitiateSsoDto, @Ip() ip: string | undefined) {
    return this.sso.initiateLogin(dto.email, ip);
  }

  @Get('callback/oidc')
  async oidcCallback(
    @Query('code') code: string | undefined,
    @Query('state') state: string | undefined,
    @Query('error') error: string | undefined,
    @Ip() ip: string | undefined,
    @Req() req: Request,
    @Res({ passthrough: false }) res: Response,
  ) {
    const flutterBase = (process.env.FLUTTER_BASE_URL ?? 'http://localhost:4200').replace(/\/?#?\/?$/, '');
    if (error) {
      return res.redirect(`${flutterBase}/#/sso-error?code=SSO_IDP_REJECTED`);
    }
    try {
      const tokens = await this.sso.handleCallback(code, state, ip, req.get('user-agent') ?? undefined);
      const params = new URLSearchParams({
        token: tokens.accessToken,
        refresh: tokens.refreshToken,
      });
      return res.redirect(`${flutterBase}/#/sso-callback?${params.toString()}`);
    } catch (err: unknown) {
      let errCode = 'SSO_FAILED';
      if (err instanceof HttpException) {
        const body = err.getResponse();
        if (typeof body === 'object' && body !== null && 'code' in body) {
          const c = (body as { code?: unknown }).code;
          if (typeof c === 'string') errCode = c;
        }
      }
      return res.redirect(`${flutterBase}/#/sso-error?code=${encodeURIComponent(errCode)}`);
    }
  }

  @Post('webhook/deactivate')
  @HttpCode(HttpStatus.OK)
  webhookDeactivate(
    @Body() dto: SsoWebhookDto,
    @Headers('x-webhook-secret') secret: string | undefined,
  ) {
    return this.sso.handleWebhookDeactivation(dto, secret);
  }
}
