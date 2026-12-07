import { onMounted, ref } from 'vue'
import { AuthApi, type Profil } from './AuthApi'

let instance: ReturnType<typeof creerAuth> | null = null

function creerAuth() {
    const api = new AuthApi()
    const mode = ref<'login' | 'register'>('login')
    const utilisateur = ref<Profil | null>(null)
    const nom = ref('')
    const email = ref('')
    const telephone = ref('')
    const motDePasse = ref('')
    const confirmation = ref('')
    const message = ref('')
    const occupe = ref(true)

    function changerMode() {
        mode.value = mode.value === 'login' ? 'register' : 'login'
        motDePasse.value = ''
        confirmation.value = ''
        message.value = ''
    }

    async function executer(action: () => Promise<void>) {
        occupe.value = true
        message.value = ''
        try {
            await action()
        } catch (erreur) {
            message.value = erreur instanceof Error ? erreur.message : 'Erreur de connexion.'
        } finally {
            occupe.value = false
        }
    }

    onMounted(() => executer(async () => {
        utilisateur.value = await api.profil()
    }))

    function soumettre() {
        return executer(async () => {
            if (mode.value === 'register') {
                if (motDePasse.value !== confirmation.value) {
                    throw new Error('Les mots de passe sont différentes')
                }

                utilisateur.value = await api.inscrire({
                    nom: nom.value,
                    email: email.value,
                    telephone: telephone.value,
                    motDePasse: motDePasse.value,
                })

                motDePasse.value = ''
                confirmation.value = ''
                return;
            }

            utilisateur.value = await api.connecter(email.value, motDePasse.value)
            motDePasse.value = ''
        });
    }

    function deconnecter() {
        return executer(async () => {
            await api.deconnecter()
            utilisateur.value = null
            mode.value = 'login'
        });
    }

    return {
        mode, utilisateur, nom, email, telephone, motDePasse, confirmation,
        message, occupe, changerMode, soumettre, deconnecter,
    }
}

export function useAuth() {
    if (!instance) {
        instance = creerAuth()
    }
    return instance
}
