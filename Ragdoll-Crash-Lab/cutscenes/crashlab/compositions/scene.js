/**
 * Crash Lab animatic — shared scene builders.
 *
 * These are ANIMATICS, not captured gameplay: the geometry below is drawn from the numbers in
 * /cutscenes/data/scene-data.json, which is dumped straight out of the game's Config by
 * tools/dump-cutscene-data.luau. So the distances, the camera framing and the timings match the
 * real game, while the art is a stylised reconstruction. Nobody should mistake it for footage.
 *
 * World -> screen: the animatics use a simple 3/4 side elevation of the course (forward = +x,
 * up = -y in CSS space), which is the clearest way to show distance and height at the same time.
 */

export const PALETTE = {
  navy: "#0a1838",
  navyLight: "#162e60",
  blue: "#006eff",
  cyan: "#8ce1ff",
  yellow: "#ffcd00",
  green: "#28be5a",
  orange: "#ff8214",
  red: "#dc3c32",
  grey: "#5f6470",
  white: "#ffffff",
  muted: "#aab6cd",
};

/** Map forward-distance studs to a pixel x inside a band. */
export function xOf(studs, band) {
  return band.x + (studs / band.maxStuds) * band.width;
}

/** Map height studs to pixel y (0 = road). */
export function yOf(studs, band) {
  return band.groundY - (studs / band.maxHeight) * band.height;
}

/** Road, walls and zone markings for the side elevation. */
export function buildCourse(stage, data, band) {
  const course = data.course;
  const mass = document.createElement("div");
  mass.className = "ground-mass";
  mass.style.top = `${band.groundY + 10}px`;
  stage.appendChild(mass);
  const road = document.createElement("div");
  road.className = "road";
  road.style.left = `${band.x}px`;
  road.style.top = `${band.groundY}px`;
  road.style.width = `${band.width}px`;
  road.style.height = "10px";
  stage.appendChild(road);

  const markings = [
    { from: 0, to: 40, label: "CONTROL DECK", color: PALETTE.grey },
    { from: 60, to: 150, label: "CRATE ALLEY", color: PALETTE.yellow },
    { from: 150, to: 240, label: "BOWLING YARD", color: PALETTE.cyan },
    { from: 240, to: 330, label: "LANDING ZONE", color: PALETTE.green },
  ];
  for (const m of markings) {
    const strip = document.createElement("div");
    strip.className = "zone-strip";
    strip.style.left = `${xOf(m.from, band)}px`;
    strip.style.top = `${band.groundY + 12}px`;
    strip.style.width = `${xOf(m.to, band) - xOf(m.from, band)}px`;
    strip.style.background = m.color;
    stage.appendChild(strip);

    const label = document.createElement("div");
    label.className = "zone-label";
    label.textContent = m.label;
    label.style.color = m.color;
    label.style.left = `${xOf(m.from, band)}px`;
    label.style.top = `${band.groundY + 20}px`;
    label.style.width = `${xOf(m.to, band) - xOf(m.from, band)}px`;
    stage.appendChild(label);
  }

  // crate stacks (3 x 5 crates at their configured distances)
  const stacks = [course.crate1, course.crate2, course.crate3];
  stacks.forEach((d, i) => {
    const stack = document.createElement("div");
    stack.className = "crate-stack";
    stack.dataset.stack = String(i);
    const w = 44;
    stack.style.left = `${xOf(d, band) - w / 2}px`;
    stack.style.width = `${w}px`;
    stack.style.top = `${band.groundY - 96}px`;
    stack.style.height = "96px";
    stage.appendChild(stack);
  });

  // pins
  const pins = document.createElement("div");
  pins.className = "pins";
  pins.style.left = `${xOf(course.pins, band) - 40}px`;
  pins.style.top = `${band.groundY - 22}px`;
  stage.appendChild(pins);

  // landing pads
  [
    { d: course.pads.bronze, c: "#cd7f32", label: "BRONZE +200" },
    { d: course.pads.silver, c: "#c8cdd7", label: "SILVER +400" },
    { d: course.pads.gold, c: PALETTE.yellow, label: "GOLD +800" },
  ].forEach((pad) => {
    const el = document.createElement("div");
    el.className = "pad";
    el.style.left = `${xOf(pad.d, band) - 14}px`;
    el.style.top = `${band.groundY + 2}px`;
    el.style.background = pad.c;
    stage.appendChild(el);
  });

  // the sign
  const sign = document.createElement("div");
  sign.className = "sign";
  sign.id = "sign";
  sign.style.left = `${xOf(course.sign, band) - 46}px`;
  sign.style.top = `${band.groundY - 96}px`;
  sign.innerHTML = `<span>CERTIFIED</span><span class="unbreak">UNBREAKABLE</span>`;
  stage.appendChild(sign);

  // the ground posts stay put when the board breaks (the tall parts in the game fall, the feet do not)
  const posts = document.createElement("div");
  posts.className = "sign-posts";
  posts.style.left = `${xOf(course.sign, band) - 28}px`;
  posts.style.top = `${band.groundY - 38}px`;
  stage.appendChild(posts);

  return { road, sign };
}

/** A little articulated Buster, standing or flying. */
export function buildBuster(x, y, scale = 1) {
  const wrapper = document.createElement("div");
  wrapper.className = "buster";
  wrapper.style.left = `${x}px`;
  wrapper.style.top = `${y}px`;
  wrapper.style.transform = `translate(-50%, -100%) scale(${scale})`;
  wrapper.innerHTML = `
    <div class="hardhat"></div>
    <div class="head"><span class="visor"></span></div>
    <div class="torso"><span class="target">◎</span></div>
    <div class="arm arm-l"></div>
    <div class="arm arm-r"></div>
    <div class="leg leg-l"></div>
    <div class="leg leg-r"></div>
  `;
  return wrapper;
}

export function buildLauncher(x, groundY) {
  const el = document.createElement("div");
  el.className = "launcher";
  el.id = "launcher";
  el.style.left = `${x - 120}px`;
  el.style.top = `${groundY - 92}px`;
  el.innerHTML = `<div class="barrel"></div><div class="base"></div><div class="coil" id="coil"></div>`;
  return el;
}

/**
 * The PA caption strip, styled as an intercom readout.
 *
 * The words are separate elements and each one fades in on its own tween. That is
 * deliberate: the frame-accurate renderer seeks the timeline instead of playing it, and
 * seek suppresses tween callbacks, so anything written from an onUpdate handler would be
 * missing from the video. Per-word opacity is pure transform-free seeking and always renders.
 */
export function buildVoCaption(stage, text = "") {
  const cap = document.createElement("div");
  cap.className = "vo-caption";
  cap.id = "vo";
  stage.appendChild(cap);
  if (text) {
    setVoText(cap, text);
  }
  return cap;
}

export function setVoText(cap, text) {
  cap.innerHTML = "";
  const words = text.split(" ");
  words.forEach((word, i) => {
    const span = document.createElement("span");
    span.className = "vo-word";
    span.style.display = "inline";
    // the trailing space lives inside the span so inline-block words keep their spacing
    span.textContent = i < words.length - 1 ? word + "\u00A0" : word;
    cap.appendChild(span);
  });
  return [...cap.querySelectorAll(".vo-word")];
}

export function buildHud(stage, { coins = 0 } = {}) {
  const hud = document.createElement("div");
  hud.className = "hud";
  hud.id = "hud";
  hud.innerHTML = `
    <div class="hud-cell"><b>COINS</b><span id="hud-coins">${coins}</span></div>
    <div class="hud-cell"><b>RUN SCORE</b><span id="hud-score">0</span></div>
    <div class="hud-cell"><b>DISTANCE</b><span id="hud-dist">0.0</span></div>
  `;
  stage.appendChild(hud);
  return hud;
}

/** Honest label so nobody mistakes an animatic for captured gameplay. */
export function buildDisclaimer(stage) {
  const d = document.createElement("div");
  d.className = "disclaimer";
  d.textContent = "ANIMATIC · reconstructed from the game's own config and camera maths · not captured gameplay";
  stage.appendChild(d);
  return d;
}

export function buildTitle(stage, { kicker, title }) {
  const t = document.createElement("div");
  t.className = "title";
  t.innerHTML = `<div class="kicker">${kicker}</div><h1>${title}</h1>`;
  stage.appendChild(t);
  return t;
}
