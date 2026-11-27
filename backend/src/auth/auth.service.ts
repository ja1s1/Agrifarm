import {
    ConflictException,
    Injectable,
    UnauthorizedException,
} from '@nestjs/common';
import { InjectRepository } from '@nestjs/typeorm';
import { QueryFailedError, Repository } from 'typeorm';
import * as argon2 from 'argon2';
import { ConnexionDto, InscriptionDto } from './auth.dto.js';
import { Utilisateur } from './utilisateur.entity.js';

@Injectable()
export class AuthService {
    constructor(
        @InjectRepository(Utilisateur)
        private readonly utilisateurs: Repository<Utilisateur>,
    ){}

    async inscrire(dto: InscriptionDto){
        const utilisateur = this.utilisateurs.create({
            nom: dto.nom,
            email: dto.email,
            telephone: dto.telephone || null,
            motDePasseHash: await argon2.hash(dto.motDePasse, {
                type: argon2.argon2id,
            }),
            actif: true,
        });

        try{
            await this.utilisateurs.save(utilisateur);
        } catch (erreur) {
            if (
                erreur instanceof QueryFailedError &&
                erreur.driverError.code === 'ER_DUP_ENTRY'
            ) {
                throw new ConflictException('Cet email est déjà utilisé.');
            }
            throw erreur;
        }
        return utilisateur.profilPublic();
    }

    async connecter(dto: ConnexionDto) {
        const utilisateur = await this.utilisateurs
            .createQueryBuilder('u')
            .addSelect('u.motDePasseHash')
            .where('u.email = :email', {email: dto.email})
            .getOne();
        if (
            !utilisateur ||
            !utilisateur.actif ||
            !(await argon2.verify(utilisateur.motDePasseHash, dto.motDePasse))
        ) {
            throw new UnauthorizedException('Email ou mot de passe incorrect');
        }
        
        return utilisateur.profilPublic();
    }

    async profil(id?: string){
        if (!id) throw new UnauthorizedException();

        const utilisateur = await this.utilisateurs.findOneBy({id, actif: true});
        if (!utilisateur) throw new UnauthorizedException();

        return utilisateur.profilPublic();
    }
}

