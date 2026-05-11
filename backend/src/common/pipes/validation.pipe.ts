import { ValidationPipe, Logger } from '@nestjs/common';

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
    
    const errorMsg = `Validation failed: ${JSON.stringify(errorDetails, null, 2)}`;
    logger.error(errorMsg);
    console.log('DEBUG VALIDATION ERROR:', errorMsg);
    
    const error = new Error('Validation failed');
    (error as any).details = errorDetails;
    return error;
  },
});
