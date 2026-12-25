// What each spell does to the room. Every effect is a function of the seconds
// since the spell, so a picture of any moment can be drawn and checked.
//   stage: prop, the object it needs; run(t, c) moves it; seconds, how long it lasts.
//   c: { prop, part(name), tint(color, share), sparks(), beam(), shield(), flash(), tip, seconds }
const clamp = value => Math.min(1, Math.max(0, value));
export const between = (t, from, to) => { const k = clamp((t - from) / (to - from)); return k * k * (3 - 2 * k); };
const HIT = 0.22; // seconds from the wand to the target
const CHEST = 1.2;

// Something that flies from the wand to the target and bursts there.
function bolt(t, c, color, height = CHEST) {
  if (t < HIT) c.beam(color, 1, t / HIT, height);
  else c.sparks(color, 'burst', t - HIT, { y: height });
}
const fall = (t, c, from = 0.5) => { c.prop.rotation.x = -1.5 * between(t, from, from + 0.7); };

const dummy = (run, seconds = 3) => ({ prop: 'dummy', run, seconds });
const crate = (run, seconds = 3) => ({ prop: 'crate', run, seconds });
const beast = (run, seconds = 3) => ({ prop: 'beast', run, seconds });

export const EFFECTS = {
  Accio: crate((t, c) => {
    c.beam(0xffe08a, 0.5, 1, 0.4, t < 0.9);
    const k = between(t, 0.15, 1.1);
    c.prop.position.z += k * 2.35;
    c.prop.position.y += Math.sin(k * Math.PI) * 0.25 + k * 0.75;
    c.prop.scale.setScalar(1 - 0.35 * k);
  }),
  Depulso: dummy((t, c) => {
    c.sparks(0x9fd4ff, 'wave', t);
    c.prop.position.z -= 1.5 * between(t, 0.15, 0.8);
    fall(t, c, 0.35);
  }),
  Levioso: dummy((t, c) => {
    c.sparks(0xfff2a8, 'rise', t);
    const k = between(t, 0.1, 0.9) * (1 - between(t, 3.4, 4));
    c.prop.position.y += k * (0.8 + 0.06 * Math.sin(t * 3));
    c.prop.rotation.z = 0.12 * k * Math.sin(t * 2);
  }, 4),
  Descendo: dummy((t, c) => {
    c.prop.position.y += 0.45 * between(t, 0, 0.2) * (1 - between(t, 0.25, 0.38));
    const k = between(t, 0.34, 0.42);
    c.prop.scale.set(1 + 0.35 * k, 1 - 0.55 * k, 1 + 0.35 * k);
    if (t > 0.36) c.sparks(0xc8a27a, 'ring', t - 0.36, { y: 0.08 });
  }),
  Diffindo: dummy((t, c) => {
    bolt(t, c, 0xff5a5a);
    const upper = c.part('upper'), k = between(t, HIT, 1);
    upper.position.x += 0.42 * k; upper.position.y -= 0.86 * k * k; upper.rotation.z = -1.4 * k;
  }),
  Expelliarmus: dummy((t, c) => {
    bolt(t, c, 0xff3b30);
    const wand = c.part('wand'), k = clamp((t - HIT) / 1.3);
    wand.position.x += 1.9 * k; wand.position.y += 3.4 * k - 4.2 * k * k; wand.rotation.z = 14 * k;
    c.prop.rotation.x = -0.25 * between(t, HIT, 0.4) * (1 - between(t, 0.6, 1.2));
  }),
  Incendio: dummy((t, c) => {
    if (t < 0.7) c.sparks(0xff8a1f, 'cone', t);
    else c.sparks(0xff7a1a, 'flames', t);
    c.tint(0x1a100b, between(t, 0.6, 2.6));
  }, 4),
  Glacius: dummy((t, c) => {
    if (t < 0.8) c.sparks(0xbfeaff, 'wave', t);
    else c.sparks(0xe8f8ff, 'rise', t);
    c.tint(0x9fdcff, between(t, 0.3, 0.9) * 0.9, 0.35);
  }, 4),
  TransformationOverland: { ...dummy((t, c) => { c.sparks(0xc78bff, 'burst', t, { y: 0.6 }); if (t > 0.2) c.become('toad'); if (t > 0.2) c.prop.position.y += Math.abs(Math.sin(t * 4)) * 0.18 * (t < 2.4); }) },
  Flipendo: dummy((t, c) => {
    bolt(t, c, 0xffb347, 0.4);
    const k = between(t, HIT, 1.2);
    c.prop.position.y += Math.sin(k * Math.PI) * 1.1 + 0.0;
    c.prop.position.z -= 0.7 * k;
    c.prop.rotation.x = -(2 * Math.PI - 1.5 + 1.5) * k - 1.5 * between(t, 1.2, 1.6);
  }),
  // The crate hangs from the wand for as long as the effect lasts.
  Wingardium: crate((t, c) => {
    c.sparks(0xfff2a8, 'rise', t);
    const k = between(t, 0.1, 0.8) * (1 - between(t, 6.4, 7));
    const [x, y] = c.aim(2.6);
    c.prop.position.x += k * (x - c.prop.position.x); c.prop.position.y += k * Math.max(0, y - 0.25);
    c.prop.rotation.y = t * 0.5 * k;
  }, 7),
  Expulso: crate((t, c) => {
    bolt(t, c, 0xffc04d, 0.3);
    if (t > HIT) { c.scatter(t - HIT); c.flash(0xffa040, t - HIT); }
  }),
  Confringo: crate((t, c) => {
    if (t < 0.45) c.sparks(0xff6a1a, 'fly', t / 0.45, { y: 0.3 });
    else { c.scatter(t - 0.45); c.flash(0xff5a1a, t - 0.45); c.sparks(0xff7a1a, 'flames', t, { y: 0.1 }); }
  }),
  Reparo: { prop: 'vase', seconds: 4, before: c => c.pieces(0), run: (t, c) => { c.sparks(0xffe9b0, 'ring', t % 1.2, { y: 0.4 }); c.pieces(between(t, 0.2, 1.8)); } },
  Revelio: { prop: 'chest', seconds: 4, run: (t, c) => { c.shield(0x5ab8ff, 0.4 + t * 2.6, 0.35 * (1 - clamp(t / 2))); c.tint(0x4db4ff, between(t, 0.8, 1.2) * (1 - between(t, 3.4, 4)) * 0.8, 0.9); } },
  Viaspecto: { prop: 'chest', seconds: 5, run: (t, c) => c.sparks(0xffe08a, 'path', t) },
  Disillusionment: { ...dummy((t, c) => { c.cloak(1 - 0.85 * between(t, 0.1, 0.8) * (1 - between(t, 5.2, 6))); c.part('upper').rotation.y = 0.9 * Math.sin(t * 2) * between(t, 0.8, 1.2); }, 6) },
  ArrestoMomentum: crate((t, c) => {
    const k = t < 0.5 ? 2.2 - 3 * t * t : 1.45 - 0.55 * between(t, 0.5, 3.4) - 0.9 * between(t, 3.4, 4);
    c.prop.position.y += Math.max(0, k);
    c.prop.rotation.z = Math.min(t, 0.5) * 1.2;
    if (t > 0.45) c.shield(0xb7a0ff, 0.6, 0.25 * (1 - between(t, 3.4, 4)), c.prop.position);
  }, 4),
  Lumos: dummy((t, c) => c.light(between(t, 0, 0.4) * (1 - between(t, 7, 8))), 8),
  cancel: dummy((t, c) => { c.light(1 - between(t, 0, 0.25)); c.sparks(0xcfd6e0, 'tip', t); }, 1.2),
  Alohomora: { prop: 'chest', seconds: 4, run: (t, c) => {
    bolt(t, c, 0x9ff0ff, 0.3);
    const lock = c.part('lock');
    lock.position.y -= 0.26 * between(t, 0.3, 0.6); lock.rotation.z = 1.2 * between(t, 0.3, 0.6);
    c.part('lid').rotation.x = -1.7 * between(t, 0.6, 1.4);
  } },
  Petrificus: dummy((t, c) => { bolt(t, c, 0xbfd8ff); c.tint(0x8c929b, between(t, HIT, 0.6)); c.prop.rotation.x = 1.5 * between(t, 0.8, 1.5); }),
  Transformation: { prop: 'chair', seconds: 4, run: (t, c) => { c.sparks(0xc78bff, 'burst', t, { y: 0.5 }); c.tint(0x2f8f83, between(t, 0.1, 0.6) * 0.9); c.prop.scale.set(1 + 0.6 * between(t, 0.2, 0.9), 1, 1); } },
  Conjuration: { prop: 'chair', seconds: 4, before: c => c.prop.scale.setScalar(0.001), run: (t, c) => { c.sparks(0xffe9b0, 'rise', t); c.prop.scale.setScalar(Math.max(0.001, between(t, 0.2, 1.2))); c.prop.rotation.y = 4 * (1 - between(t, 0.2, 1.4)); } },
  Vanishment: { prop: 'chair', seconds: 3, run: (t, c) => { c.sparks(0xb9c6ff, 'rise', t); c.prop.scale.setScalar(Math.max(0.001, 1 - between(t, 0.2, 1))); c.prop.rotation.y = 5 * between(t, 0, 1); } },
  Nutritio: beast((t, c) => { c.prop.position.z += 1.2 * between(t, 0, 1); c.part('head').rotation.x = 0.35 * Math.sin(t * 9) * between(t, 1, 1.3); c.sparks(0x8cff9a, 'rise', t); }, 4),
  Placato: beast((t, c) => { c.part('tail').rotation.y = Math.sin(t * 14) * 0.7; c.part('head').rotation.z = 0.3 * Math.sin(t * 4); c.sparks(0xffc6e4, 'rise', t); }, 4),
  Sanctuarium: beast((t, c) => { const k = between(t, 0.2, 1.3); c.prop.scale.setScalar(Math.max(0.001, 1 - k)); c.prop.position.z += 2.5 * k; c.prop.position.y += 1.1 * k; c.sparks(0xd0b3ff, 'rise', t); }),
  Plant: dummy((t, c) => { if (t < 0.4) c.sparks(0x7ed957, 'fly', t / 0.4, { y: 0.6 }); else c.sparks(0x7ed957, 'burst', t - 0.4, { y: 0.6 }); c.prop.rotation.z = 0.2 * Math.sin(t * 20) * between(t, 0.4, 0.5) * (1 - between(t, 1.4, 2)); }, 2),
  PewPew: dummy((t, c) => { bolt(t, c, 0xff5b4d); c.prop.rotation.x = -0.18 * Math.sin(Math.max(0, t - HIT) * 14) * Math.exp(-4 * Math.max(0, t - HIT)); }, 1.6),
  Protego: dummy((t, c) => { c.shield(0x7fb8ff, 0.75, 0.4 * (1 - between(t, 1.4, 2)), 'player'); if (t > 0.3 && t < 1.2) c.sparks(0xff5b4d, 'burst', t - 0.3, { player: true }); }, 2),
  Oppugno: { ...dummy((t, c) => { c.extra('crate', between(t, 0.1, 0.55)); if (t > 0.55) { c.sparks(0xc59a6a, 'burst', t - 0.55, { y: CHEST }); fall(t, c, 0.55); } }) },
  Tormentum: dummy((t, c) => { c.sky(0x7de3ff, t); c.flash(0x7de3ff, t); if (t > 0.15) { c.sparks(0x9deaff, 'burst', t - 0.15, { y: CHEST }); c.scatter(t - 0.15); } }),
  Crucio: dummy((t, c) => { c.beam(0xff2a2a, 1, 1, CHEST, t < 2); c.prop.rotation.z = 0.12 * Math.sin(t * 40) * (t < 2.2); c.part('upper').rotation.x = 0.4 * between(t, 0.2, 0.8); }),
  Imperius: dummy((t, c) => { c.sparks(0x66ff8a, 'rise', t); c.prop.position.x += 0.5 * Math.sin(t * 1.6) * between(t, 0.5, 1); c.prop.rotation.y = 6.28 * between(t, 1, 3.4); }, 4),
  Avadakedavra: dummy((t, c) => { c.beam(0x35ff5a, 2.2, clamp(t / HIT), CHEST, t < 0.7); c.flash(0x35ff5a, t - HIT); if (t > HIT) c.sparks(0x35ff5a, 'burst', t - HIT, { y: CHEST }); fall(t, c, 0.35); }),
};
const KEYS = { 1: 'PewPew', 2: 'PewPew', 3: 'PewPew', 4: 'PewPew', R: 'Revelio', V: 'Viaspecto', LCLICK: 'PewPew', Q: 'Protego', Z: 'Oppugno', X: 'Tormentum', Y: 'Protego', cancel: 'cancel' };

// The spell an output of the adapter stands for. All-in-One casts by slot; outside the
// duel nothing is equipped, so the room only shows that something was cast.
export function spellOf(output) {
  const name = output.split(':')[1].replace('Spell_', '');
  return KEYS[name] ?? name;
}

export const effectOf = output => EFFECTS[spellOf(output)] ?? EFFECTS.PewPew;
