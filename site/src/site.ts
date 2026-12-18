// Réglages communs du site.
export const SITE = {
  name: 'FouLove',
  tagline: 'la messagerie privée des couples',
  description:
    'FouLove est la messagerie privée de votre couple : messages, photos, instants, souvenirs et lettres, chiffrés de bout en bout. Rien que vous deux, pas même nous.',
  email: 'hello@josuecode.com',
  github: 'https://github.com/J0su3Code/foulov',
  security: 'https://github.com/J0su3Code/foulov/blob/main/docs/SECURITY.md',
  // Projet Supabase de production : adresse et clé publique (publishable), faites pour être dans un client.
  supabaseUrl: 'https://uaxouzccldvjhktcavlk.supabase.co',
  supabaseKey: 'sb_publishable_GqiIydWfya1m107-H-GCMw_22LSnrxn',
  // Fiche Google Play. `playLive` : l'app est publiée en production (18 déc. 2026). Les boutons « Bientôt sur Google
  // Play » sont devenus le badge officiel « Disponible sur Google Play ».
  play: 'https://play.google.com/store/apps/details?id=org.foulov.app',
  playLive: true,
};

export const NAV = [
  { href: '/guide/', label: 'Guide' },
  { href: '/securite/', label: 'Sécurité' },
  { href: '/confidentialite/', label: 'Confidentialité' },
  { href: '/aide/', label: 'Aide' },
];
