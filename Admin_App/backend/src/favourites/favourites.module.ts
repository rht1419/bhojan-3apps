import { Module } from '@nestjs/common';
import { FavouritesController } from './controllers/favourites.controller.js';
import { FavouritesService } from './services/favourites.service.js';
import { PrismaModule } from '../prisma/prisma.module.js';
import { RedisModule } from '../redis/redis.module.js';

@Module({
    imports: [PrismaModule, RedisModule],
    controllers: [FavouritesController],
    providers: [FavouritesService],
    exports: [FavouritesService],
})
export class FavouritesModule { }
