import { ValidationPipe, Logger, BadRequestException } from '@nestjs/common';

const logger = new Logger('ValidationPipe');

export const globalValidationPipe = new ValidationPipe({
  whitelist: true,
  forbidNonWhitelisted: true,
  transform: true,
  transformOptions: { enableImplicitConversion: true },
  exceptionFactory: (errors) => {
    const errorDetails = errors.map(error => ({
      property: error.property,
      constraints: error.constraints,
      value: error.value,
      children: error.children?.map(child => ({
        property: child.property,
        constraints: child.constraints,
        value: child.value,
      }))
    }));
    
    logger.error(`Validation failed: ${JSON.stringify(errorDetails, null, 2)}`);
    return new BadRequestException({ message: 'Validation failed', details: errorDetails });
  },
});
