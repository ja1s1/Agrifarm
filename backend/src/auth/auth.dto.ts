import {Transform } from 'class-transformer';
import{
    IsEmail,
    IsOptional,
    IsString,
    Length,
    MaxLength,
} from 'class-validator';

function nettoyerTexte({ value }: {value: unknown}){
    return typeof value === 'string' ? value.trim() : value;
}

function normaliserEmail({ value }: {value: unknown}){
    return typeof value === 'string' ? value.trim().toLowerCase(): value;
}

export class ConnexionDto {
    @Transform(normaliserEmail)
    @IsEmail()
    @MaxLength(190)
    email!: string;

    @IsString()
    @Length(1, 128)
    motDePasse!: string;
}

export class InscriptionDto {
    @Transform(nettoyerTexte)
    @IsString()
    @Length(1, 150)
    nom!: string;

    @Transform(normaliserEmail)
    @IsEmail()
    @MaxLength(190)
    email!: string;

    @IsOptional()
    @Transform(nettoyerTexte)
    @IsString()
    @MaxLength(30)
    telephone!: string | null;

    @IsString()
    @Length(5, 128, {
        message: 'Le mot de passe doit contenir entre 5 et 128 caractères.',
    })
    motDePasse!: string;

}