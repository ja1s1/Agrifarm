import {
    Body, Controller, Get, HttpCode, Post, Req, Session,
} from '@nestjs/common';
import type {Session as SessionExpress, SessionData} from 'express-session';
import { ConnexionDto, InscriptionDto } from './auth.dto.js';
import { AuthService } from './auth.service.js';
import type { Request } from 'express';

declare module 'express-session' {
    interface SessionData {
        utilisateurId?: string;
    }
}

@Controller('auth')
export class AuthController {
    constructor(private readonly auth: AuthService) {}

    @Post('register')
    inscrire(@Body() dto: InscriptionDto) {
        return this.auth.inscrire(dto);
    }

    @Post('login')
    @HttpCode(200)
    async connecter(
        @Body() dto: ConnexionDto,
        @Session() session: SessionExpress,
        @Req() requete: Request,
    ) {
        const utilisateur = await this.auth.connecter(dto);

        await new Promise<void>((resolve, reject) => {
            session.regenerate((erreur)=> {
                if (erreur) return reject(erreur);
                resolve();
            });
        });

        requete.session.utilisateurId = utilisateur.id;
        return utilisateur;
    }

    @Get('me')
    profil(@Session() session: SessionExpress & Partial<SessionData>){
        return this.auth.profil(session.utilisateurId);
    }

    @Post('logout')
    @HttpCode(204)
    async deconnecter(@Session() session: SessionExpress){
        await new Promise<void>((resolve, reject)=>{
            session.destroy((erreur)=>{
                if (erreur) return reject(erreur);
                resolve();
            });
        });
    }
}
