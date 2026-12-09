// Conversation d'exemple entre les deux comptes de démonstration (Inès à Montréal, Sami à Lyon).
// Les heures sont en UTC (minutes depuis minuit) : chaque téléphone les affiche à son heure locale, le serveur en UTC.

export type Who = 'ines' | 'sami';

export interface DemoMessage {
  from: Who;
  kind: 'text' | 'photo' | 'voice';
  text?: string;
  src?: string;
  alt?: string;
  length?: string;
  react?: string;
  at: number;
  size: string;
}

export const PEOPLE = {
  ines: { name: 'Inès', city: 'Montréal', offset: -5 * 60, account: '7f3a…c2' },
  sami: { name: 'Sami', city: 'Lyon', offset: 60, account: '1d9e…40' },
} as const;

export const CONVERSATION: DemoMessage[] = [
  { from: 'ines', kind: 'text', text: 'Je suis allée au lac cet après-midi. Il ne manquait que toi.', at: 21 * 60 + 38, size: '1 Ko' },
  { from: 'ines', kind: 'photo', src: '/img/demo/lac.webp', alt: 'Inès de dos, dans un canoë sur un lac', at: 21 * 60 + 38, size: '256 Ko', react: '♥' },
  { from: 'sami', kind: 'text', text: 'Tu rames mieux que moi de toute façon.', at: 21 * 60 + 40, size: '1 Ko' },
  { from: 'ines', kind: 'voice', length: '0:21', at: 21 * 60 + 41, size: '32 Ko' },
  { from: 'sami', kind: 'text', text: 'Dans 15 jours je suis là. Et c’est moi qui rame.', at: 21 * 60 + 43, size: '1 Ko' },
];

/** L'heure du dernier message, affichée dans la barre d'état. */
export const NOW = 21 * 60 + 43;

export function clock(minutes: number): string {
  const m = (((minutes % 1440) + 1440) % 1440) | 0;
  return `${String(Math.floor(m / 60)).padStart(2, '0')}:${String(m % 60).padStart(2, '0')}`;
}

/** Hauteurs (px) des barres d'un message vocal : une forme fixe, qui ressemble à une voix. */
export const WAVE = Array.from({ length: 30 }, (_, i) => 5 + Math.round(16 * Math.abs(Math.sin(i * 1.7) * Math.cos(i * 0.45))));

/** Du « bruit » base64 reproductible, pour montrer à quoi ressemble un contenu chiffré. */
export function noise(length: number, seed: number): string {
  const B64 = 'ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789+/';
  let s = seed;
  let out = '';
  for (let i = 0; i < length; i++) {
    s = (s * 16807) % 2147483647;
    out += B64[s % 64];
  }
  return out;
}
