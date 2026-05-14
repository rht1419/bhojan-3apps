import { Controller, Post, Put, Get, Body, Req, HttpCode, HttpStatus, UseGuards, Query, UploadedFile, UseInterceptors, BadRequestException } from '@nestjs/common';
import { FileInterceptor } from '@nestjs/platform-express';
import type { Request } from 'express';
import { VendorService } from '../services/vendor.service.js';
import { VendorActivateDto } from '../dto/vendor-activate.dto.js';
import { VendorLoginDto } from '../dto/vendor-login.dto.js';
import { VendorProfileUpdateDto } from '../dto/vendor-profile-update.dto.js';
import { VendorSelfRegisterDto } from '../dto/vendor-self-register.dto.js';
import { VendorRequestOtpDto } from '../dto/vendor-request-otp.dto.js';
import { VendorVerifyOtpDto } from '../dto/vendor-verify-otp.dto.js';
import { JwtAuthGuard } from '../../auth/guards/jwt.guard.js';
import { RolesGuard } from '../../auth/guards/roles.guard.js';
import { Roles } from '../../auth/decorators/roles.decorator.js';
import { CurrentUser } from '../../auth/decorators/current-user.decorator.js';
import type { JwtPayload } from '../../auth/services/jwt.service.js';
import { Role } from '@prisma/client';

@Controller('vendor/auth')
export class VendorController {
  constructor(private vendor: VendorService) {}

  // Self-registration — public
  @Post('register')
  @HttpCode(HttpStatus.OK)
  selfRegister(@Body() dto: VendorSelfRegisterDto) {
    return this.vendor.selfRegister(dto);
  }

  @Post('request-otp')
  @HttpCode(HttpStatus.OK)
  requestOtp(@Body() dto: VendorRequestOtpDto) {
    return this.vendor.requestRegistrationOtp(dto);
  }

  @Post('verify-otp')
  @HttpCode(HttpStatus.OK)
  verifyOtp(@Body() dto: VendorVerifyOtpDto, @Req() req: Request) {
    return this.vendor.verifyRegistrationOtp(dto, req.ip, req.headers['user-agent']);
  }

  // EP-17
  @Post('activate')
  @HttpCode(HttpStatus.OK)
  activate(@Body() dto: VendorActivateDto) {
    return this.vendor.activate(dto);
  }

  // EP-18
  @Post('login')
  @HttpCode(HttpStatus.OK)
  login(@Body() dto: VendorLoginDto, @Req() req: Request) {
    return this.vendor.login(dto, req.ip, req.headers['user-agent']);
  }

  // EP-19b
  @Get('profile')
  @HttpCode(HttpStatus.OK)
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.VENDOR)
  getProfile(@CurrentUser() user: JwtPayload) {
    return this.vendor.getProfile(user.sub);
  }

  // EP-19
  @Put('profile')
  @HttpCode(HttpStatus.OK)
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.VENDOR)
  updateProfile(@CurrentUser() user: JwtPayload, @Body() dto: VendorProfileUpdateDto) {
    return this.vendor.updateProfile(user.sub, dto);
  }

  // POST /vendor/auth/documents — upload a single document
  @Post('documents')
  @HttpCode(HttpStatus.CREATED)
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.VENDOR)
  @UseInterceptors(FileInterceptor('file'))
  uploadDocument(
    @CurrentUser() user: JwtPayload,
    @Query('doc_type') docType: string,
    @UploadedFile() file: any,
  ) {
    if (!file) throw new BadRequestException({ code: 'VALIDATION_ERROR', message: 'No file uploaded.' });
    if (!docType) throw new BadRequestException({ code: 'VALIDATION_ERROR', message: 'doc_type query param is required.' });
    return this.vendor.uploadDocument(user.sub, docType, file);
  }

  // GET /vendor/auth/documents — list own documents
  @Get('documents')
  @HttpCode(HttpStatus.OK)
  @UseGuards(JwtAuthGuard, RolesGuard)
  @Roles(Role.VENDOR)
  getDocuments(@CurrentUser() user: JwtPayload) {
    return this.vendor.getDocuments(user.sub);
  }
}