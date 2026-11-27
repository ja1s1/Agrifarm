import { Module } from '@nestjs/common';
import { TypeOrmModule } from '@nestjs/typeorm';
import { AuthController } from './auth.controller.js';
import { AuthService } from './auth.service.js';
import { Utilisateur } from './utilisateur.entity.js';

@Module({
    imports: [TypeOrmModule.forFeature([Utilisateur])],
    controllers: [AuthController],
    providers: [AuthService],
})
export class AuthModule {}