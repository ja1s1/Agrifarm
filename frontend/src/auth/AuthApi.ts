export interface Profil {
    id: string;
    nom: string;
    email: string;
    telephone: string | null;
    actif: boolean;
}

export interface Inscription {
    nom: string;
    email: string;
    telephone: string | null;
    motDePasse: string;
}

export class AuthApi {
    private async envoyer(route: string, donnees?: object): Promise<Response> {
        const response = await fetch(`/api/auth/${route}`,{
            method: 'POST',
            headers: {'Content-Type': 'application/json'},
            body: JSON.stringify(donnees ?? {}),
        });

        if (!response.ok){
            const erreur = await response.json().catch(() =>({}));
            const message = Array.isArray(erreur.message)
                ? erreur.message.join('')
                : erreur.message;
            throw new Error(message || `Erreur HTTP ${response.status}`);    
        }
        return response;
    }

    async inscrire(donnees: Inscription): Promise<void> {
        await this.envoyer('register', donnees);
    }

    async connecter(email: string, motDePasse: string): Promise<Profil>{
        const response = await this.envoyer('login', {email, motDePasse});
        return response.json();
    }

    async profil(): Promise<Profil | null>{
        const response = await fetch('/api/auth/me');
        if(response.status === 401) return null;
        if(!response.ok) throw new Error('Impossible de charger le profil.');
        return response.json();
    }

    async deconnecter(): Promise<void>{
        await this.envoyer('logout');
    }
}