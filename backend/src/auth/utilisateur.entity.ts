import { Column, Entity,PrimaryGeneratedColumn } from "typeorm";

@Entity('utilisateur')
export class Utilisateur {
    @PrimaryGeneratedColumn({ type: 'bigint', unsigned: true})
    id!: string;

    @Column({ type: 'varchar', length: 150})
    nom!: string;

    @Column({ type: 'varchar', length: 190, unique: true})
    email!: string;

    @Column({ type: 'varchar', length: 30, nullable: true })
    telephone!: string | null;
    
    @Column({ name: 'mot_de_passe_hash', type: 'varchar', length: 255, select: false})
    motDePasseHash!: string;

    @Column({ type: 'boolean', default: true})
    actif!: boolean;

    profilPublic(){
        return{
            id: this.id,
            nom: this.nom,
            email: this.email,
            telephone: this.telephone,
            actif: this.actif,
        };
    }
}