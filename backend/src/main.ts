import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { globalValidationPipe } from './common/pipes/validation.pipe.js';
import { HttpExceptionFilter } from './common/filters/http-exception.filter.js';
import { ResponseInterceptor } from './common/interceptors/response.interceptor.js';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  app.useGlobalPipes(globalValidationPipe);
  app.useGlobalFilters(new HttpExceptionFilter());
  app.useGlobalInterceptors(new ResponseInterceptor());

  app.enableCors({ origin: '*' });

  const port = process.env['PORT'] ?? 3000;
  await app.listen(port);
  console.log(`Bhojan backend running on http://localhost:${port}`);
}

bootstrap();
