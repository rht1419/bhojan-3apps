import { NestFactory } from '@nestjs/core';
import { AppModule } from './app.module.js';
import { globalValidationPipe } from './common/pipes/validation.pipe.js';
import { HttpExceptionFilter } from './common/filters/http-exception.filter.js';
import { ResponseInterceptor } from './common/interceptors/response.interceptor.js';
import { SwaggerModule, DocumentBuilder } from '@nestjs/swagger';

async function bootstrap() {
  const app = await NestFactory.create(AppModule);

  // #region agent log H10 request ingress
  app.use((req, _res, next) => {
    console.log(`[DBG-H10] ingress method=${req.method} url=${req.url} origin=${req.headers.origin ?? 'NA'}`);
    next();
  });
  // #endregion

  app.useGlobalPipes(globalValidationPipe);
  app.useGlobalFilters(new HttpExceptionFilter());
  app.useGlobalInterceptors(new ResponseInterceptor());

  const allowedOrigins = new Set([
    'http://localhost:3000',
    'http://localhost:8080',
    'http://localhost:54749',
  ]);
  const localhostWithPortPattern = /^http:\/\/localhost:\d+$/;

  app.enableCors({
    origin: (origin, callback) => {
      if (!origin) {
        callback(null, true);
        return;
      }

      if (allowedOrigins.has(origin) || localhostWithPortPattern.test(origin)) {
        callback(null, true);
        return;
      }

      callback(new Error(`CORS blocked for origin: ${origin}`), false);
    },
    credentials: true,
  });

  const swaggerConfig = new DocumentBuilder()
    .setTitle('Bhojan API')
    .setDescription('REST API for the Bhojan food ordering platform')
    .setVersion('1.0')
    .addBearerAuth()
    .build();
  const document = SwaggerModule.createDocument(app, swaggerConfig);
  SwaggerModule.setup('api/docs', app, document);

  const port = process.env['PORT'] ?? 3000;
  await app.listen(port);
  console.log(`Bhojan backend running on http://localhost:${port}`);
  console.log(`Swagger docs available at http://localhost:${port}/api/docs`);
}

bootstrap();
