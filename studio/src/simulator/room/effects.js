// What each spell does to the room. Every effect is a function of the seconds
// since the spell, so a picture of any moment can be drawn and checked.
//   stage: prop, the object it needs; run(t, c) moves it; seconds, how long it lasts.
//   c: { prop, part(name), tint(color, share), sparks(color, kind, t), beam(), shield(), encase(), flash(), aim() }
// Red spells harm, purple ones push and pull, yellow ones control, as the game colours them; no two look the same.
const clamp = value => Math.min(1, Math.max(0, value));
export const between = (t, from, to) => { const k = clamp((t - from) / (to - from)); return k * k * (3 - 2 * k); };
const HIT = 0.22; // seconds from the wand to the target
const CHEST = 1.2;

const RED = 0xff3b30, PURPLE = 0xb56bff, YELLOW = 0xffd84a, ICE = 0xbfeaff, GOLD = 0xffe9b0;

// Something that travels from the wand to the target in the shape of `kind` and then does `impact`.
function shot(t, c, color, kind, y, impact) {
  if (t < HIT) c.sparks(color, kind, t / HIT, { y });
  else impact(t - HIT);
}
const fall = (t, c, from = 0.5) => { c.prop.rotation.x = -1.5 * between(t, from, from + 0.7); };

const dummy = (run, seconds = 3) => ({ prop: 'dummy', run, seconds });
const crate = (run, seconds = 3) => ({ prop: 'crate', run, seconds });
const beast = (run, seconds = 3) => ({ prop: 'beast', run, seconds });

export const EFFECTS = {
  Accio: crate((t, c) => {
    if (t < 1.1) c.sparks(PURPLE, 'pull', (t * 1.3) % 1, { y: 0.4 });
    const k = between(t, 0.15, 1.1);
    c.prop.position.z += k * 2.35;
    c.prop.position.y += Math.sin(k * Math.PI) * 0.25 + k * 0.75;
    c.prop.scale.setScalar(1 - 0.35 * k);
  }),
  // A blast of force that pushes the target away.
  Depulso: dummy((t, c) => {
    if (t < 0.3) c.sparks(PURPLE, 'wave', t);
    else c.shield(PURPLE, 0.3 + (t - 0.3) * 2.2, 0.35 * (1 - between(t, 0.3, 0.9)), c.prop.position);
    c.prop.position.z -= 1.5 * between(t, 0.15, 0.8);
    fall(t, c, 0.35);
  }),
  Levioso: dummy((t, c) => {
    c.sparks(YELLOW, 'orbit', t);
    const k = between(t, 0.1, 0.9) * (1 - between(t, 3.4, 4));
    c.prop.position.y += k * (0.8 + 0.06 * Math.sin(t * 3));
    c.prop.rotation.z = 0.12 * k * Math.sin(t * 2);
  }, 4),
  Descendo: dummy((t, c) => {
    c.prop.position.y += 0.45 * between(t, 0, 0.2) * (1 - between(t, 0.25, 0.38));
    const k = between(t, 0.34, 0.42);
    c.prop.scale.set(1 + 0.35 * k, 1 - 0.55 * k, 1 + 0.35 * k);
    if (t < 0.36) c.sparks(PURPLE, 'rain', t, { y: 1.2 });
    else c.sparks(0xc8a27a, 'ring', t - 0.36, { y: 0.08 });
  }),
  Diffindo: dummy((t, c) => {
    shot(t, c, 0xffd0d0, 'fly', CHEST, since => c.sparks(RED, 'slash', since, { y: CHEST }));
    const upper = c.part('upper'), k = between(t, HIT, 1);
    upper.position.x += 0.42 * k; upper.position.y -= 0.86 * k * k; upper.rotation.z = -1.4 * k;
  }),
  Expelliarmus: dummy((t, c) => {
    shot(t, c, RED, 'spiral', CHEST, since => c.sparks(0xffe0a0, 'burst', since, { y: CHEST }));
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
    if (t < 0.5) c.sparks(ICE, 'cone', t);
    c.tint(0x9fdcff, between(t, 0.3, 0.9) * 0.9, 0.35);
    c.encase(ICE, 0.45 * between(t, 0.35, 0.8) * (1 - between(t, 3.4, 4)));
  }, 4),
  TransformationOverland: dummy((t, c) => {
    shot(t, c, YELLOW, 'spiral', 0.6, since => c.sparks(0xc78bff, 'burst', since, { y: 0.6 }));
    if (t < HIT) return;
    c.become('toad');
    c.prop.position.y += Math.abs(Math.sin(t * 4)) * 0.18 * (t < 2.4);
  }),
  Flipendo: dummy((t, c) => {
    shot(t, c, PURPLE, 'fly', 0.4, since => c.sparks(PURPLE, 'orbit', since, { y: 0.9 }));
    const k = between(t, HIT, 1.2);
    c.prop.position.y += Math.sin(k * Math.PI) * 1.1;
    c.prop.position.z -= 0.7 * k;
    c.prop.rotation.x = -2 * Math.PI * k - 1.5 * between(t, 1.2, 1.6);
  }),
  // The crate hangs from the wand for as long as the effect lasts.
  Wingardium: crate((t, c) => {
    c.sparks(0xfff2a8, 'rise', t);
    const k = between(t, 0.1, 0.8) * (1 - between(t, 6.4, 7));
    const [x, y] = c.aim(2.6);
    c.prop.position.x += k * (x - c.prop.position.x); c.prop.position.y += k * Math.max(0, y - 0.25);
    c.prop.rotation.y = t * 0.5 * k;
  }, 7),
  // Bombarda: a charge that arcs over and blows the target apart with a shockwave.
  Expulso: crate((t, c) => {
    if (t < 0.35) return c.sparks(0xfff0d0, 'lob', t / 0.35, { y: 0.3 });
    c.scatter(t - 0.35);
    c.flash(0xffa040, t - 0.35);
    c.shield(0xffb060, 0.2 + (t - 0.35) * 4, 0.45 * (1 - between(t, 0.35, 0.9)), c.prop.position);
  }),
  Confringo: crate((t, c) => {
    if (t < 0.45) c.sparks(0xff6a1a, 'fly', t / 0.45, { y: 0.3 });
    else { c.scatter(t - 0.45); c.flash(0xff5a1a, t - 0.45); c.sparks(0xff7a1a, 'flames', t, { y: 0.1 }); }
  }),
  Reparo: { prop: 'vase', seconds: 4, before: c => c.pieces(0), run: (t, c) => { c.sparks(GOLD, 'implode', t % 1.2, { y: 0.4 }); c.pieces(between(t, 0.2, 1.8)); } },
  Revelio: { prop: 'chest', seconds: 4, run: (t, c) => { c.shield(0x5ab8ff, 0.4 + t * 2.6, 0.35 * (1 - clamp(t / 2))); c.tint(0x4db4ff, between(t, 0.8, 1.2) * (1 - between(t, 3.4, 4)) * 0.8, 0.9); } },
  Viaspecto: { prop: 'chest', seconds: 5, run: (t, c) => c.sparks(0xffe08a, 'path', t) },
  Disillusionment: { ...dummy((t, c) => { c.cloak(1 - 0.85 * between(t, 0.1, 0.8) * (1 - between(t, 5.2, 6))); c.part('upper').rotation.y = 0.9 * Math.sin(t * 2) * between(t, 0.8, 1.2); }, 6) },
  ArrestoMomentum: crate((t, c) => {
    if (t > 0.45) c.sparks(YELLOW, 'orbit', (t - 0.45) * 0.3, { y: c.prop.position.y + 0.3 });
    const k = t < 0.5 ? 2.2 - 3 * t * t : 1.45 - 0.55 * between(t, 0.5, 3.4) - 0.9 * between(t, 3.4, 4);
    c.prop.position.y += Math.max(0, k);
    c.prop.rotation.z = Math.min(t, 0.5) * 1.2;
    if (t > 0.45) c.shield(YELLOW, 0.6, 0.25 * (1 - between(t, 3.4, 4)), c.prop.position);
  }, 4),
  Lumos: dummy((t, c) => c.light(between(t, 0, 0.4) * (1 - between(t, 7, 8))), 8),
  cancel: dummy((t, c) => { c.light(1 - between(t, 0, 0.25)); c.sparks(0xcfd6e0, 'tip', t); }, 1.2),
  Alohomora: { prop: 'chest', seconds: 4, run: (t, c) => {
    if (t < HIT) c.beam(GOLD, 0.4, t / HIT, 0.3);
    else c.sparks(GOLD, 'tip', t * 3, { y: 0.35 });
    const lock = c.part('lock');
    lock.position.y -= 0.26 * between(t, 0.3, 0.6); lock.rotation.z = 1.2 * between(t, 0.3, 0.6);
    c.part('lid').rotation.x = -1.7 * between(t, 0.6, 1.4);
  } },
  // White bands bind the target, which turns to stone and topples.
  Petrificus: dummy((t, c) => {
    if (t < HIT) c.beam(0xe8f0ff, 1, t / HIT, CHEST);
    else c.sparks(0xe8f0ff, 'orbit', t - HIT);
    c.tint(0x8c929b, between(t, HIT, 0.6));
    c.prop.rotation.x = 1.5 * between(t, 0.8, 1.5);
  }),
  Transformation: { prop: 'chair', seconds: 4, run: (t, c) => { c.sparks(YELLOW, 'orbit', t, { y: 0.5 }); c.tint(0x2f8f83, between(t, 0.1, 0.6) * 0.9); c.prop.scale.set(1 + 0.6 * between(t, 0.2, 0.9), 1, 1); } },
  Conjuration: { prop: 'chair', seconds: 4, before: c => c.prop.scale.setScalar(0.001), run: (t, c) => { c.sparks(0x9fc4ff, 'implode', t, { y: 0.5 }); c.prop.scale.setScalar(Math.max(0.001, between(t, 0.6, 1.4))); c.prop.rotation.y = 4 * (1 - between(t, 0.6, 1.6)); } },
  Vanishment: { prop: 'chair', seconds: 3, run: (t, c) => { if (t > 0.2) c.sparks(0xdfe6ff, 'burst', (t - 0.2) * 0.5, { y: 0.5 }); c.prop.scale.setScalar(Math.max(0.001, 1 - between(t, 0.2, 1))); c.prop.rotation.y = 5 * between(t, 0, 1); } },
  // Food lobbed to the beast, which comes to eat it.
  Nutritio: beast((t, c) => {
    if (t < 0.6) c.sparks(0xd9a04a, 'lob', t / 0.6, { y: 0.2 });
    else c.sparks(0x8cff9a, 'rise', t);
    c.prop.position.z += 1.2 * between(t, 0.4, 1.4);
    c.part('head').rotation.x = 0.35 * Math.sin(t * 9) * between(t, 1.4, 1.7);
  }, 4),
  Placato: beast((t, c) => { c.part('tail').rotation.y = Math.sin(t * 14) * 0.7; c.part('head').rotation.z = 0.3 * Math.sin(t * 4); c.sparks(0xffc6e4, 'rise', t); }, 4),
  // The beast is drawn into the player's bag.
  Sanctuarium: beast((t, c) => {
    const k = between(t, 0.2, 1.3);
    if (t < 1.3) c.sparks(0xcfe4ff, 'pull', (t * 1.4) % 1, { y: 0.6 });
    else c.flash(0xcfe4ff, t - 1.3);
    c.prop.scale.setScalar(Math.max(0.001, 1 - k)); c.prop.position.z += 2.5 * k; c.prop.position.y += 1.1 * k;
  }),
  PewPew: dummy((t, c) => {
    shot(t, c, 0xff8a70, 'fly', CHEST, since => c.sparks(0xff8a70, 'burst', since * 2, { y: CHEST }));
    c.prop.rotation.x = -0.18 * Math.sin(Math.max(0, t - HIT) * 14) * Math.exp(-4 * Math.max(0, t - HIT));
  }, 1.6),
  Protego: dummy((t, c) => { c.shield(0x7fb8ff, 0.75, 0.4 * (1 - between(t, 1.4, 2)), 'player'); if (t > 0.3 && t < 1.2) c.sparks(0xff5b4d, 'burst', t - 0.3, { player: true }); }, 2),
  Oppugno: dummy((t, c) => { c.extra('crate', between(t, 0.1, 0.55)); if (t > 0.55) { c.sparks(0xc59a6a, 'burst', t - 0.55, { y: CHEST }); fall(t, c, 0.55); } }),
  Tormentum: dummy((t, c) => { c.sky(0x7de3ff, t); c.flash(0x7de3ff, t); if (t > 0.15) { c.sparks(0x9deaff, 'burst', t - 0.15, { y: CHEST }); c.scatter(t - 0.15); } }),
  Crucio: dummy((t, c) => { if (t < 2) c.sparks(RED, 'lightning', t, { y: CHEST }); c.prop.rotation.z = 0.12 * Math.sin(t * 40) * (t < 2.2); c.part('upper').rotation.x = 0.4 * between(t, 0.2, 0.8); }),
  Imperius: dummy((t, c) => {
    if (t < 0.6) c.beam(0xb6ff5a, 0.3, clamp(t / HIT), 1.5);
    else c.sparks(0xb6ff5a, 'orbit', t - 0.6, { y: 1.5 });
    c.prop.position.x += 0.5 * Math.sin(t * 1.6) * between(t, 0.5, 1); c.prop.rotation.y = 6.28 * between(t, 1, 3.4);
  }, 4),
  Avadakedavra: dummy((t, c) => {
    if (t < 0.6) c.sparks(0x35ff5a, 'lightning', t, { y: CHEST });
    else c.sparks(0x35ff5a, 'burst', t - 0.6, { y: CHEST });
    c.beam(0x35ff5a, 1.6, clamp(t / HIT), CHEST, t < 0.6);
    c.flash(0x35ff5a, t - HIT);
    fall(t, c, 0.35);
  }),
};
const BY_BUTTON = { Y: 'Protego' };

// The spell an output of the adapter stands for.
export function spellOf(output) {
  const name = output.split(':')[1].replace('Spell_', '');
  return BY_BUTTON[name] ?? name;
}

// Buttons and what is on the body do nothing to the room.
export const effectOf = output => EFFECTS[spellOf(output)];
