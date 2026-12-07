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
            credentials: 'include',
        });

        if (!response.ok){
            throw new Error(await this.extraireMessage(response) || `Erreur HTTP ${response.status}`);
        }
        return response;
    }

    private async extraireMessage(response: Response): Promise<string> {
        const contentType = response.headers.get('content-type') ?? '';
        if (!contentType.includes('application/json')) {
            const texte = await response.text().catch(() => '');
            return texte
                ? `Erreur du serveur (${response.status}): ${texte.slice(0, 200)}`
                : `Erreur HTTP ${response.status}`;
        }
        try {
            const erreur = await response.json();
            const message = Array.isArray(erreur.message)
                ? erreur.message.join('')
                : erreur.message;
            return message || `Erreur HTTP ${response.status}`;
        } catch {
            return `Erreur HTTP ${response.status}`;
        }
    }

    private async lireJson<T>(response: Response): Promise<T> {
        const contentType = response.headers.get('content-type') ?? '';
        if (!contentType.includes('application/json')) {
            const texte = await response.text().catch(() => '');
            throw new Error(
                `Réponse inattendue du serveur (${response.status}). `
                + `Vérifiez que le backend NestJS est démarré sur http://127.0.0.1:3000.`
                + (texte ? ` Détails: ${texte.slice(0, 200)}` : '')
            );
        }
        return response.json() as Promise<T>;
    }

    async inscrire(donnees: Inscription): Promise<Profil> {
        const response = await this.envoyer('register', donnees);
        return this.lireJson<Profil>(response);
    }

    async connecter(email: string, motDePasse: string): Promise<Profil>{
        const response = await this.envoyer('login', {email, motDePasse});
        return this.lireJson<Profil>(response);
    }

    async profil(): Promise<Profil | null>{
        const response = await fetch('/api/auth/me', { credentials: 'include' });
        if(response.status === 401) return null;
        if(!response.ok) throw new Error('Impossible de charger le profil.');
        return this.lireJson<Profil | null>(response);
    }

    async deconnecter(): Promise<void>{
        await this.envoyer('logout');
    }
}
