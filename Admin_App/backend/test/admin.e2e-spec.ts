import { Test, TestingModule } from '@nestjs/testing';
import { INestApplication } from '@nestjs/common';
import request from 'supertest';
import { AppModule } from './../src/app.module.js';

describe('AdminOrdersController (e2e)', () => {
  let app: INestApplication;

  beforeAll(async () => {
    const moduleFixture: TestingModule = await Test.createTestingModule({
      imports: [AppModule],
    }).compile();

    app = moduleFixture.createNestApplication();
    await app.init();
  });

  afterAll(async () => {
    await app.close();
  });

  // Admin routes are placeholders, so we just test that the endpoints exist and return 200 OK
  // Wait, if no AuthGuard is present, they will just respond with 200 and empty text.
  describe('GET /admin/orders', () => {
    it('should return 200 OK', async () => {
      const response = await request(app.getHttpServer())
        .get('/admin/orders')
        .expect(200);
      
      // Because the method is empty (TODO inside), it returns empty body or nothing.
      expect(response.status).toBe(200);
    });
  });

  describe('POST /admin/orders/:id/refund', () => {
    it('should return 201 Created or 200 OK', async () => {
      const response = await request(app.getHttpServer())
        .post('/admin/orders/123/refund')
        .send({ reason: 'testing' });
      
      expect([200, 201]).toContain(response.status);
    });
  });
});
