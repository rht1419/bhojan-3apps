import { Module } from '@nestjs/common';
import { JwtModule } from '@nestjs/jwt';
import { VendorController } from './controllers/vendor.controller.js';
import { VendorService } from './services/vendor.service.js';
import { AuthModule } from '../auth/auth.module.js';
import { AuditModule } from '../audit/audit.module.js';

@Module({
  imports: [JwtModule.register({}), AuthModule, AuditModule],
  controllers: [VendorController],
  providers: [VendorService],
})
export class VendorModule {}
