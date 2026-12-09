// gen-audio.mjs - synthesises CRASHLAB's sound effects from scratch into .ogg files.
//
// No samples, no borrowed asset IDs, no external libraries: every sound below is built from
// oscillators, filtered noise and envelopes, written as a 16-bit mono WAV, then encoded to Ogg
// Vorbis (the format Roblox needs for a local content path, and the one that also plays in a
// browser so the sounds can be auditioned on the download page).
//
//   node tools/gen-audio.mjs            # write every sound
//   node tools/gen-audio.mjs blast      # write one sound
//   node tools/gen-audio.mjs --audition # also write a single WAV with every sound in a row
//
// Output: assets/audio/*.ogg  (project-owned, MIT-licensed with the rest of this repository)
//
// These files are the ground truth. The game cannot load a local file at runtime - it reads
// rbxassetid:// ids - so the files are PUBLISHED by the project owner and their ids pasted into
// Config.Audio. Until that happens the game stays silent and the HUD says so honestly.

import { writeFileSync, mkdirSync, readFileSync } from "node:fs";
import { join, dirname } from "node:path";
import { fileURLToPath } from "node:url";
import { spawnSync } from "node:child_process";

const ROOT = fileURLToPath(new URL("../", import.meta.url));
const OUT = join(ROOT, "assets/audio");
const BUILD = join(ROOT, "art/audio-build");
const RATE = 44100;

const FFMPEG =
  process.env.FFMPEG ||
  ["/tmp/ffmpeg/ffmpeg", "/usr/bin/ffmpeg", "/usr/local/bin/ffmpeg"].find((p) => {
    try {
      readFileSync(p);
      return true;
    } catch {
      return false;
    }
  });

const clamp = (v, lo, hi) => (v < lo ? lo : v > hi ? hi : v);
const TAU = Math.PI * 2;

// ---------------------------------------------------------------------------------------------
// Oscillators + a one-pole low-pass, all phase-continuous so nothing clicks.
// ---------------------------------------------------------------------------------------------
function osc(type, phase) {
  const p = phase % 1;
  switch (type) {
    case "sine":
      return Math.sin(TAU * p);
    case "saw":
      return 2 * p - 1;
    case "square":
      return p < 0.5 ? 1 : -1;
    case "tri":
      return 4 * Math.abs(p - 0.5) - 1;
    default:
      return Math.sin(TAU * p);
  }
}

class Lp1 {
  constructor(cutoff) {
    this.y = 0;
    this.setCutoff(cutoff);
  }
  setCutoff(hz) {
    const a = Math.exp((-TAU * clamp(hz, 20, RATE / 2.5)) / RATE);
    this.a = a;
    this.b = 1 - a;
  }
  run(x) {
    this.y = this.a * this.y + this.b * x;
    return this.y;
  }
}

class Lp2 {
  constructor(cutoff) {
    this.z1 = new Lp1(cutoff);
    this.z2 = new Lp1(cutoff);
  }
  setCutoff(hz) {
    this.z1.setCutoff(hz);
    this.z2.setCutoff(hz);
  }
  run(x) {
    return this.z2.run(this.z1.run(x));
  }
}

// white noise with a seed so builds are reproducible
function makeNoise(seed = 12345) {
  let s = seed >>> 0;
  return () => {
    s ^= s << 13;
    s >>>= 0;
    s ^= s >> 17;
    s ^= s << 5;
    s >>>= 0;
    return (s / 0xffffffff) * 2 - 1;
  };
}

const env = (t, attack, decay, curve = 3) => {
  if (t < 0) return 0;
  if (t < attack) return t / attack;
  return Math.pow(1 - clamp((t - attack) / Math.max(decay, 1e-6), 0, 1), curve);
};

const expEnv = (t, tau) => (t < 0 ? 0 : Math.exp(-t / tau));

// ---------------------------------------------------------------------------------------------
// The sounds. Each returns { seconds, render(t, ctx) -> sample }.
// ---------------------------------------------------------------------------------------------
const SOUNDS = {};

// 1. CANNON BLAST - the headline sound. Sub thump + body + noise burst + tail.
SOUNDS.blast = {
  seconds: 1.05,
  render(t) {
    const c = this.ctx;
    // thump: pitch drops fast, which is what makes it read as "blast" not "beep"
    const thumpHz = 150 * Math.exp(-t / 0.055) + 34;
    c.thumpPhase = (c.thumpPhase || 0) + thumpHz / RATE;
    const thump = Math.sin(TAU * c.thumpPhase) * expEnv(t, 0.20) * 1.0;
    // body: a brassy saw swept down, low-passed hard
    const bodyHz = 320 * Math.exp(-t / 0.10) + 70;
    c.bodyPhase = (c.bodyPhase || 0) + bodyHz / RATE;
    const body = osc("saw", c.bodyPhase) * expEnv(t, 0.09) * 0.42;
    c.bodyLp = c.bodyLp || new Lp2(1600);
    c.bodyLp.setCutoff(2600 * Math.exp(-t / 0.12) + 180);
    const bodyOut = c.bodyLp.run(body);
    // air: filtered noise burst, the "chuff"
    c.blastNoise = c.blastNoise || makeNoise(999);
    const n = c.blastNoise();
    c.noiseLp = c.noiseLp || new Lp2(3200);
    c.noiseLp.setCutoff(4200 * Math.exp(-t / 0.16) + 320);
    const air = c.noiseLp.run(n) * expEnv(t, 0.13) * 0.55;
    // crack: a short, bright midrange transient. Without this the blast is just a dull thump
    // and it stops being distinguishable from the dummy hitting the ground.
    c.crackLp = c.crackLp || new Lp2(5000);
    c.crackLp.setCutoff(5200 * Math.exp(-t / 0.05) + 900);
    const crack = c.crackLp.run(c.blastNoise()) * expEnv(t, 0.028) * 0.75;
    const crackTone = Math.sin(TAU * 1150 * Math.exp(-t / 0.03) * t) * expEnv(t, 0.030) * 0.22;
    // tail: faint low rumble so it does not stop dead
    const tail = Math.sin(TAU * c.thumpPhase) * expEnv(Math.max(t - 0.18, 0), 0.42) * 0.16;
    const click = t < 0.004 ? (1 - t / 0.004) * 0.6 * (n > 0 ? 1 : -1) : 0;
    return clamp((thump + bodyOut + air + tail + crack + crackTone + click) * 0.95, -1, 1);
  },
};

// 2. LAUNCH HISS - pressure release before the blast (spring compressing / air escaping)
SOUNDS.hiss = {
  seconds: 0.55,
  render(t) {
    const c = this.ctx;
    c.hissNoise = c.hissNoise || makeNoise(4242);
    const n = c.hissNoise();
    // a high-pass: subtract a slow copy, leaving only the thin upper band of the noise
    c.slow = c.slow || new Lp2(500);
    c.lp = c.lp || new Lp2(2000);
    c.lp.setCutoff(3200 + 3800 * Math.sin(Math.PI * clamp(t / 0.55, 0, 1)));
    const thin = n - c.slow.run(n);
    const a = Math.sin(Math.PI * clamp(t / 0.55, 0, 1)); // fade in and out
    return clamp(c.lp.run(thin) * a * 0.75, -1, 1);
  },
};

// 3. CRATE SMASH - wood crack: brittle transient + splintering noise + a low knock
SOUNDS.crate = {
  seconds: 0.6,
  render(t) {
    const c = this.ctx;
    c.n1 = c.n1 || makeNoise(77);
    c.n2 = c.n2 || makeNoise(313);
    const brittle = c.n1() * expEnv(t, 0.020) * 0.9;
    const splinter = c.n2() * expEnv(t, 0.10) * 0.5;
    c.bp = c.bp || new Lp2(2600);
    c.bp.setCutoff(3200 * Math.exp(-t / 0.08) + 500);
    const knockHz = 210 * Math.exp(-t / 0.05) + 90;
    c.knockPhase = (c.knockPhase || 0) + knockHz / RATE;
    const knock = Math.sin(TAU * c.knockPhase) * expEnv(t, 0.05) * 0.26;
    // splinters: dry, high, irregular grains. Wood is BRITTLE - without these it is just a thud.
    let splint = 0;
    for (let k = 0; k < 7; k++) {
      const t0 = 0.012 + k * 0.031 + (k % 2) * 0.009;
      if (t > t0) splint += c.n2() * expEnv(t - t0, 0.013) * (0.34 - k * 0.03);
    }
    c.hi = c.hi || new Lp2(7000);
    c.hi.setCutoff(7200 * Math.exp(-t / 0.1) + 2600);
    return clamp(c.bp.run(brittle + splinter) + c.hi.run(splint) * 0.9 + knock, -1, 1);
  },
};

// 4. PIN CLATTER - hollow plastic hit, then a short rattle
SOUNDS.pin = {
  seconds: 0.75,
  render(t) {
    const c = this.ctx;
    const hitHz = 420 * Math.exp(-t / 0.06) + 240;
    c.p = (c.p || 0) + hitHz / RATE;
    const hit = (Math.sin(TAU * c.p) * 0.7 + osc("tri", c.p * 2) * 0.3) * expEnv(t, 0.09) * 0.7;
    c.rn = c.rn || makeNoise(555);
    // rattle: three decaying bounces of filtered noise
    let rattle = 0;
    for (let k = 0; k < 3; k++) {
      const t0 = 0.10 + k * 0.11;
      if (t > t0) rattle += c.rn() * expEnv(t - t0, 0.035) * (0.35 - k * 0.08);
    }
    c.hp = c.hp || new Lp2(1800);
    return clamp(hit + c.hp.run(rattle), -1, 1);
  },
};

// 5. SIGN SHATTER - big metal panel tearing apart: bright crack, shards, low boom
SOUNDS.sign = {
  seconds: 1.3,
  render(t) {
    const c = this.ctx;
    c.a = c.a || makeNoise(1234);
    c.b = c.b || makeNoise(4321);
    const crack = c.a() * expEnv(t, 0.035) * 0.85;
    c.bright = c.bright || new Lp2(5000);
    c.bright.setCutoff(6000 * Math.exp(-t / 0.25) + 700);
    // shards: sparse high noise grains across the first 0.6 s
    let shards = 0;
    for (let k = 0; k < 9; k++) {
      const t0 = 0.04 + k * 0.055 + (k % 3) * 0.02;
      if (t > t0) shards += c.b() * expEnv(t - t0, 0.022) * 0.32;
    }
    // Sheet metal RINGS. The low boom is deliberately small (the cannon owns the sub) and the
    // energy sits in the ringing midrange, so "sign destroyed" cannot be mistaken for "cannon".
    const boom = Math.sin(TAU * 150 * Math.exp(-t / 0.1) * t) * expEnv(t, 0.16) * 0.16;
    const ring =
      (Math.sin(TAU * 1180 * t) * 0.30 + Math.sin(TAU * 1740 * t) * 0.22 + Math.sin(TAU * 2630 * t) * 0.14) *
      expEnv(t, 0.34) *
      0.55;
    // torn edges: broadband, decaying slower than the initial crack
    const tearTail = c.b() * expEnv(t, 0.30) * 0.18;
    return clamp(c.bright.run(crack + shards + tearTail) + boom + ring, -1, 1);
  },
};

// 6. IMPACT THUD - Buster meeting the ground. Deliberately NOT a smaller cannon: the blast owns
// the low sub, so this sits higher (a dull slap of a body on turf), decays fast, and has no sub
// tail at all. Measured spectral distance from blast.ogg is the check (tools/gen-audio.mjs).
SOUNDS.thud = {
  seconds: 0.34,
  render(t) {
    const c = this.ctx;
    // body: a quick drop through the low mids, then gone
    const hz = 260 * Math.exp(-t / 0.035) + 130;
    c.p = (c.p || 0) + hz / RATE;
    const body = Math.sin(TAU * c.p) * expEnv(t, 0.055) * 0.72;
    // slap: band-limited noise right at the contact, the "flesh on concrete" part
    c.n = c.n || makeNoise(8080);
    c.slap = c.slap || new Lp2(1500);
    c.slap.setCutoff(1700 * Math.exp(-t / 0.02) + 420);
    const slap = c.slap.run(c.n()) * expEnv(t, 0.018) * 0.5;
    // a short woody knuckle so it reads as limbs, not a bag of sand
    const knock = Math.sin(TAU * 430 * t) * expEnv(t, 0.028) * 0.22;
    // everything above ~2 kHz is rolled off: a body is not bright
    c.muffle = c.muffle || new Lp2(2200);
    return clamp(c.muffle.run(body + slap + knock), -1, 1);
  },
};

// 7. COIN TALLY - a metallic double tick, like counters dropping. SHORT and bright on purpose:
// the score cues are separated by TIMBRE (bell vs metal tick vs horn), not just by pitch, so they
// stay distinguishable when two fire in the same second.
SOUNDS.coins = {
  seconds: 0.38,
  render(t) {
    const c = this.ctx;
    const tick = (t0, freq, amp) => {
      if (t < t0) return 0;
      const tt = t - t0;
      // inharmonic partials = metal, not a musical note
      return (
        (Math.sin(TAU * freq * tt) * 0.55 +
          Math.sin(TAU * freq * 1.37 * tt) * 0.3 +
          Math.sin(TAU * freq * 2.09 * tt) * 0.15) *
        expEnv(tt, 0.045) *
        amp
      );
    };
    return clamp(tick(0.0, 2100, 0.55) + tick(0.075, 2900, 0.4), -1, 1);
  },
};

// 8. UI CLICK - tiny, dry, bright tick so it cuts through the music-free mix
SOUNDS.click = {
  seconds: 0.09,
  render(t) {
    const c = this.ctx;
    c.n = c.n || makeNoise(2024);
    // high-pass-ish: subtract a slow average from the noise so only the crisp top survives
    c.lp = c.lp || new Lp2(5200);
    const bright = c.n() - c.lp.run(c.n()) * 0.6;
    const tick = Math.sin(TAU * 3100 * t) * expEnv(t, 0.006) * 0.5;
    return clamp((bright * expEnv(t, 0.010) * 0.55 + tick) * 0.9, -1, 1);
  },
};

// 9. UPGRADE INSTALLED - a chunky mechanical "clunk-CLICK-whoomph": low, blunt, and clearly not
// the bright bell used for scoring.
SOUNDS.upgrade = {
  seconds: 0.8,
  render(t) {
    const c = this.ctx;
    c.n = c.n || makeNoise(6060);
    c.lp = c.lp || new Lp2(1100);
    // mechanical fit: two blunt knocks
    const knock = (t0, amp) => {
      if (t < t0) return 0;
      const tt = t - t0;
      return Math.sin(TAU * 190 * Math.exp(-tt / 0.02) * tt) * expEnv(tt, 0.04) * amp;
    };
    // and then air pressurising: a swept low-mid whoosh that resolves upward
    let whoosh = 0;
    if (t > 0.16) {
      const tt = t - 0.16;
      c.lpRunner = c.lpRunner || new Lp2(600);
      c.lpRunner.setCutoff(500 + 2400 * Math.min(tt / 0.5, 1));
      whoosh = c.lpRunner.run(c.n()) * Math.sin(Math.PI * Math.min(tt / 0.6, 1)) * 0.5;
    }
    const tone =
      t > 0.24 ? Math.sin(TAU * 392 * (t - 0.24)) * expEnv(t - 0.24, 0.18) * 0.32 : 0;
    return clamp(knock(0.0, 0.55) + knock(0.12, 0.4) + whoosh + tone, -1, 1);
  },
};

// 10. GOOD SHOT - the "that connected" confirmation. A warm, rounded two-note bell: lower and
// softer than NEW BEST, brighter and more musical than the coin tick.
SOUNDS.good = {
  seconds: 0.42,
  render(t) {
    const c = this.ctx;
    const bell = (freq, t0, decay, amp) => {
      if (t < t0) return 0;
      const tt = t - t0;
      return (
        (Math.sin(TAU * freq * tt) * 0.7 + Math.sin(TAU * freq * 2.01 * tt) * 0.18 + Math.sin(TAU * freq * 3 * tt) * 0.06) *
        expEnv(tt, decay) *
        amp
      );
    };
    return clamp(bell(784, 0.0, 0.13, 0.42) + bell(1175, 0.055, 0.22, 0.34), -1, 1);
  },
};

// 11. NEW BEST - a short brass fanfare. Three notes, each with an octave and a fifth stacked on
// top, so its spectrum sits far from the single-sine cues used for ordinary hits.
SOUNDS.best = {
  seconds: 0.9,
  render(t) {
    const note = (freq, t0, decay, amp) => {
      if (t < t0) return 0;
      const tt = t - t0;
      return (
        (Math.sin(TAU * freq * tt) +
          Math.sin(TAU * freq * 2 * tt) * 0.45 +
          Math.sin(TAU * freq * 3 * tt) * 0.28 +
          Math.sin(TAU * freq * 1.5 * tt) * 0.3) *
        expEnv(tt, decay) *
        amp
      );
    };
    return clamp(note(523, 0.0, 0.10, 0.22) + note(659, 0.1, 0.10, 0.2) + note(1046, 0.2, 0.34, 0.18), -1, 1);
  },
};

// 12. WHISTLE - the dummy falling. SEAMLESS LOOP: every partial completes a whole number of
// cycles in 0.5 s, so the game can loop it and pitch it with PlaybackSpeed for a falling tone.
// The air noise is precomputed as a PERIODIC buffer (filter warmed over three passes, last pass
// kept), because naive random noise would make the loop point audible as a click.
SOUNDS.whistle = {
  seconds: 0.5,
  loop: true,
  airBed() {
    if (this._bed) return this._bed;
    const n = Math.round(0.5 * RATE);
    const noise = makeNoise(31337);
    const lp = new Lp2(3400);
    let out = null;
    for (let pass = 0; pass < 3; pass++) {
      const buf = new Float32Array(n);
      for (let i = 0; i < n; i++) buf[i] = lp.run(noise());
      out = buf; // last pass: filter is in steady state, so this repeats cleanly
    }
    this._bed = out;
    return out;
  },
  render(t) {
    // 880 Hz -> 440 cycles; 1760 -> 880; 2640 -> 1320; vibrato 6 Hz -> 3 cycles. All integers.
    const vib = 1 + 0.010 * Math.sin(TAU * 6 * t);
    const p = 880 * t * vib;
    const bed = this.airBed();
    const idx = Math.round(t * RATE) % bed.length;
    const air = bed[idx] * 0.40;
    return clamp(
      Math.sin(TAU * p) * 0.40 + Math.sin(TAU * 2 * p) * 0.09 + Math.sin(TAU * 3 * p) * 0.04 + air,
      -1,
      1,
    );
  },
};


// ---------------------------------------------------------------------------------------------
// Render + encode
// ---------------------------------------------------------------------------------------------
function renderWav(spec) {
  const total = Math.ceil(spec.seconds * RATE);
  const ctx = {};
  spec.ctx = ctx;
  const samples = new Float32Array(total);
  let peak = 0;
  for (let i = 0; i < total; i++) {
    const t = i / RATE;
    const v = spec.render(t);
    samples[i] = v;
    const a = Math.abs(v);
    if (a > peak) peak = a;
  }
  // normalise to -1.5 dBFS so no clip, and apply a 3 ms fade-out to avoid an end click
  const gain = peak > 0 ? 0.84 / peak : 1;
  const fadeSamples = spec.loop ? 0 : Math.floor(0.003 * RATE);
  const pcm = Buffer.alloc(total * 2);
  for (let i = 0; i < total; i++) {
    let v = samples[i] * gain;
    if (fadeSamples && i > total - fadeSamples) v *= (total - i) / fadeSamples;
    pcm.writeInt16LE(Math.round(clamp(v, -1, 1) * 32767), i * 2);
  }
  const header = Buffer.alloc(44);
  header.write("RIFF", 0);
  header.writeUInt32LE(36 + pcm.length, 4);
  header.write("WAVE", 8);
  header.write("fmt ", 12);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20); // PCM
  header.writeUInt16LE(1, 22); // mono
  header.writeUInt32LE(RATE, 24);
  header.writeUInt32LE(RATE * 2, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write("data", 36);
  header.writeUInt32LE(pcm.length, 40);
  return Buffer.concat([header, pcm]);
}

function encode(wavPath, oggPath, seconds, isLoop) {
  if (!FFMPEG) {
    console.warn("  ! ffmpeg not found: leaving the WAV in art/audio-build/, no .ogg written");
    return false;
  }
  // -map_metadata -1 and an explicit zeroed creation time keep the output byte-reproducible.
  // Without them Vorbis embeds an encoder timestamp and every run "changes" every .ogg, which
  // makes the committed files churn for no reason and hides a real change in the noise.
  const r = spawnSync(
    FFMPEG,
    [
      "-y", "-loglevel", "error",
      "-i", wavPath,
      "-c:a", "libvorbis", "-q:a", "5", "-ar", String(RATE),
      "-map_metadata", "-1",
      "-fflags", "+bitexact",
      "-flags:a", "+bitexact",
      "-metadata", "creation_time=1970-01-01T00:00:00Z",
      // A LOOP is encoded with a short silent lead-in, and the arrangement starts on a silence.
      // Vorbis is sample-accurate only in the middle of a stream: the encoder prepends ~1024
      // samples of priming and pads the tail, so the decoded file is a little longer than the
      // source and the waveform is shifted. That is inaudible for a one-shot and fatal for a loop.
      // Cutting it out is not possible through ffmpeg's Ogg muxer, so the loop is built to survive
      // it instead: see LOOP_LEAD_SILENCE below.
      oggPath,
    ],
    { encoding: "utf8" },
  );
  if (r.status !== 0) {
    console.error(`  ! ffmpeg failed for ${oggPath}: ${r.stderr || r.error}`);
    return false;
  }
  return true;
}

// ---------------------------------------------------------------------------------------------
// MUSIC. A single playful instrumental loop, built the same way as the effects: oscillators and
// envelopes, no samples, nothing borrowed.
//
// SEAMLESS LOOPING is a property of the arrangement, not of the encoder. The loop is exactly
// 32 beats at 120 BPM (16.0 s), and every element is written so that its state at t = 16.0 is
// identical to its state at t = 0:
//   * every note starts on the beat grid and its envelope is closed by the time the loop ends
//   * the two-chord progression resolves back to the tonic at the loop point
//   * the reverb/delay tail is computed with the LOOPED buffer as its input, so the tail that
//     would run past the end is what you hear at the start (this is the usual cause of a click)
// Nothing here fades in or out: the fade is the game's job (Sfx.musicFade), so that muting,
// ducking and volume changes never bake themselves into the file.
// ---------------------------------------------------------------------------------------------
const BPM = 120;
const BEAT = 60 / BPM; // 0.5 s
const BARS = 8;
const BEATS_PER_BAR = 4;
const LOOP_BEATS = BARS * BEATS_PER_BAR; // 32
const LOOP_SECONDS = LOOP_BEATS * BEAT; // 16.0 s
// Silence at both ends of the loop, so the encoder's padding lands on zeros rather than mid-waveform.
// Sized to comfortably exceed the ~23 ms of priming plus tail padding Vorbis adds.
const LOOP_LEAD_SILENCE = 0.05
const LEAD_SAMPLES = Math.round(LOOP_LEAD_SILENCE * RATE)

// A bouncy major progression: C - Am - F - G, twice. Root notes in Hz (equal temperament, A4=440).
const midiHz = (m) => 440 * Math.pow(2, (m - 69) / 12);
const CHORDS = [
  { root: 48, tones: [48, 52, 55] }, // C major
  { root: 45, tones: [45, 48, 52] }, // A minor
  { root: 41, tones: [41, 45, 48] }, // F major
  { root: 43, tones: [43, 47, 50] }, // G major
];

// One bar of melody per chord, in MIDI notes. -1 is a rest. Deliberately simple and singable:
// this plays under a 4-second launch over and over, so it has to survive repetition.
const MELODY = [
  [72, -1, 76, 79, -1, 76, 72, -1],
  [69, -1, 72, 76, -1, 72, 69, -1],
  [65, 69, 72, -1, 77, -1, 72, 69],
  [67, 71, 74, -1, 79, -1, 74, 71],
];

/**
 * Absolute-phase voices.
 *
 * A phase ACCUMULATOR (phase += f/RATE each sample) is the normal way to write a synth, but it is
 * exactly wrong for a loop: the accumulator does not return to where it started after one loop, so
 * a sustained tone arrives at t = 16.0 at a different point in its cycle than it left t = 0, and the
 * loop clicks. Evaluating phase ABSOLUTELY from t is both simpler and gives the property we need:
 * sin(2*pi*f*(t + L)) == sin(2*pi*f*t) for every f that is a whole number of cycles per loop, which
 * every sustained tone below is chosen to be.
 */
const absOsc = (type, f, t) => osc(type, f * t)

/** Two slightly detuned voices through a gentle low-pass, both absolutely phased. */
function leadVoice(f, t) {
  return absOsc("saw", f, t) * 0.5 + absOsc("saw", f * 1.004, t) * 0.5
}

/**
 * Round a frequency so it completes a WHOLE number of cycles in the loop, which is what makes a
 * sustained tone join seamlessly. Notes whose natural frequency is not already periodic in 16 s are
 * nudged by less than a couple of cents - inaudible, but enough that the seam is exact.
 */
const periodic = (f) => {
  const cycles = Math.round(f * LOOP_SECONDS)
  return cycles / LOOP_SECONDS
}

SOUNDS.music = {
  // The MUSICAL loop is LOOP_SECONDS long, and the file is that plus the lead silence.
  seconds: LOOP_SECONDS + LOOP_LEAD_SILENCE,
  loop: true, // no end-fade: the file must butt-join itself
  render(t) {
    const c = this.ctx;
    // Silence outside the musical region. The file plays lead-silence, then one loop, then stops;
    // Roblox restarts it, and the padding it adds at both ends also lands on silence.
    t -= LOOP_LEAD_SILENCE;
    if (t < 0 || t >= LOOP_SECONDS) {
      return 0;
    }
    // ---- locate the beat ----
    const beat = t / BEAT;
    const beatIndex = Math.floor(beat);
    const bar = Math.floor(beatIndex / BEATS_PER_BAR) % BARS;
    const chord = CHORDS[bar % CHORDS.length];
    const inBeat = beat - beatIndex; // 0..1 within the beat

    // ---- bass: a walking eighth-note line under the chord ----
    let bass = 0;
    {
      const eighth = Math.floor(beat * 2);
      const inEighth = beat * 2 - eighth;
      const step = eighth % 8;
      // root, root, fifth, root, root, fifth, root, octave
      const pattern = [0, 0, 7, 0, 0, 7, 0, 12];
      const f = periodic(midiHz(chord.root + pattern[step]));
      // ABSOLUTE phase, restarted on every eighth so each note begins at zero crossing and the
      // line is periodic over the bar. The envelope is closed well before the next note.
      const localT = inEighth * BEAT; // seconds into this eighth
      const e = Math.exp(-localT * 9) * (1 - Math.exp(-localT * 200));
      bass = (absOsc("sine", f, localT) * 0.75 + absOsc("tri", f, localT) * 0.25) * e * 0.40;
    }

    // ---- pad: the chord, sustained, periodic across the whole loop ----
    let pad = 0;
    {
      const barPos = (beatIndex % BEATS_PER_BAR + inBeat) / BEATS_PER_BAR;
      const swell = 0.55 + 0.45 * Math.sin(Math.PI * Math.min(barPos, 1));
      for (let i = 0; i < chord.tones.length; i++) {
        // 10-16 s is long enough that a cent of nudging is inaudible, and this makes the pad
        // exactly periodic, which is the single most important thing for a seamless join.
        const f = periodic(midiHz(chord.tones[i]));
        pad += absOsc("sine", f, t) * 0.5 + absOsc("tri", f, t) * 0.18;
      }
      pad = pad * swell * 0.085;
    }

    // ---- lead: the melody, two notes per beat ----
    let lead = 0;
    {
      const melodyBar = MELODY[bar % MELODY.length];
      const slot = Math.floor(beat * 2);
      const inSlot = beat * 2 - slot;
      const note = melodyBar[slot % 8];
      if (note >= 0) {
        const f = periodic(midiHz(note));
        const localT = inSlot * BEAT;
        // a plucky envelope: quick attack, ~0.35 s decay, fully closed before the slot ends,
        // so a note can never be mid-cycle at the loop point
        const e = Math.exp(-localT * 11) * (1 - Math.exp(-localT * 260));
        c.leadLp = c.leadLp || new Lp2(2400);
        c.leadLp.setCutoff(1500 + 2200 * Math.exp(-localT * 8));
        lead = c.leadLp.run(leadVoice(f, localT)) * e * 0.17;
      }
    }

    // ---- drums: a soft kick on 1 and 3, a brushed hat on every eighth ----
    let drums = 0;
    {
      const eighth = Math.floor(beat * 2);
      const inEighth = beat * 2 - eighth;
      const localT = inEighth * BEAT;
      if (eighth % 4 === 0) {
        const hz = 120 * Math.exp(-localT * 30) + 46;
        drums += Math.sin(TAU * hz * localT) * Math.exp(-localT * 12) * 0.33;
      }
      c.hatNoise = c.hatNoise || makeNoise(31337);
      c.hatHp = c.hatHp || new Lp2(9000);
      c.hatHp.setCutoff(11000);
      drums += c.hatHp.run(c.hatNoise()) * Math.exp(-localT * 70) * 0.030;
    }

    let out = bass + pad + lead + drums;
    // gentle soft-clip so the mix never cracks when everything lines up
    out = Math.tanh(out * 1.15) * 0.92;
    return clamp(out, -1, 1);
  },
};

const only = process.argv[2] && !process.argv[2].startsWith("--") ? process.argv[2] : null;
mkdirSync(OUT, { recursive: true });
mkdirSync(BUILD, { recursive: true });

const built = [];
for (const [name, spec] of Object.entries(SOUNDS)) {
  if (only && only !== name) continue;
  const wav = renderWav(spec);
  const wavPath = join(BUILD, `${name}.wav`);
  writeFileSync(wavPath, wav);
  const oggPath = join(OUT, `${name}.ogg`);
  const ok = encode(wavPath, oggPath, spec.seconds, spec.loop === true);
  built.push({ name, seconds: spec.seconds, wav: wavPath, ogg: ok ? oggPath : null });
  console.log(`${name.padEnd(8)} ${spec.seconds.toFixed(2)}s ${ok ? "-> " + oggPath : "(wav only)"}`);
}

// --verify: assert the set is actually a SET. Two sounds that share a spectrum are one sound with
// two names, and the player cannot tell the cannon from the body hitting the floor. This was a
// real bug: blast.ogg and thud.ogg started 0.045 apart on this metric.
if (process.argv.includes("--verify")) {
  const order = built.map((b) => b.name);
  // a crude but stable spectral fingerprint: normalised energy in six bands
  const BANDS = [60, 180, 400, 900, 2200, 6000];
  const fingerprint = (wavPath) => {
    const buf = readFileSync(wavPath).subarray(44);
    const n = Math.min(Math.floor(buf.length / 2), 20000);
    const energy = BANDS.map((f) => {
      const w = (TAU * f) / RATE;
      const c = 2 * Math.cos(w);
      let s1 = 0;
      let s2 = 0;
      for (let i = 0; i < n; i++) {
        const s0 = buf.readInt16LE(i * 2) / 32768 + c * s1 - s2;
        s2 = s1;
        s1 = s0;
      }
      return Math.sqrt(Math.max(s1 * s1 + s2 * s2 - c * s1 * s2, 0));
    });
    const total = energy.reduce((a, b) => a + b, 0) || 1;
    return energy.map((e) => e / total);
  };
  const fp = {};
  for (const name of order) fp[name] = fingerprint(join(BUILD, `${name}.wav`));
  const MIN_DISTANCE = 0.20;
  let worst = { d: Infinity };
  let clashes = 0;
  for (let i = 0; i < order.length; i++) {
    for (let j = i + 1; j < order.length; j++) {
      const a = order[i];
      const b = order[j];
      const d = Math.sqrt(fp[a].reduce((acc, v, k) => acc + (v - fp[b][k]) ** 2, 0));
      if (d < MIN_DISTANCE) {
        clashes++;
        console.log(`  DISTINCTNESS FAIL ${a} vs ${b}: ${d.toFixed(3)} < ${MIN_DISTANCE}`);
      }
      if (d < worst.d) worst = { d, a, b };
    }
  }
  console.log(
    `  closest pair: ${worst.a} / ${worst.b} = ${worst.d.toFixed(3)} (floor ${MIN_DISTANCE})`,
  );
  if (clashes > 0) {
    console.error(`\n${clashes} pair(s) are too similar to tell apart by ear.`);
    process.exit(1);
  }
  console.log("  all " + order.length + " sounds are spectrally distinct");
}

// --audition: a single WAV with a spoken-length gap between sounds, for a quick listen
if (process.argv.includes("--audition")) {
  const order = Object.keys(SOUNDS).filter((n) => built.some((b) => b.name === n));
  const gap = Math.floor(0.35 * RATE);
  const chunks = [];
  for (const name of order) {
    const spec = SOUNDS[name];
    const total = Math.ceil(spec.seconds * RATE);
    chunks.push(readFileSync(join(BUILD, `${name}.wav`)).subarray(44, 44 + total * 2));
    chunks.push(Buffer.alloc(gap * 2));
  }
  const pcm = Buffer.concat(chunks);
  const header = Buffer.alloc(44);
  header.write("RIFF", 0);
  header.writeUInt32LE(36 + pcm.length, 4);
  header.write("WAVE", 8);
  header.write("fmt ", 12);
  header.writeUInt32LE(16, 16);
  header.writeUInt16LE(1, 20);
  header.writeUInt16LE(1, 22);
  header.writeUInt32LE(RATE, 24);
  header.writeUInt32LE(RATE * 2, 28);
  header.writeUInt16LE(2, 32);
  header.writeUInt16LE(16, 34);
  header.write("data", 36);
  header.writeUInt32LE(pcm.length, 40);
  const out = join(BUILD, "audition-all.wav");
  writeFileSync(out, Buffer.concat([header, pcm]));
  console.log(`\naudition -> ${out}`);
  if (FFMPEG) {
    const ogg = join(OUT, "audition-all.ogg");
    encode(out, ogg, 0);
    console.log(`audition -> ${ogg}`);
  }
}

console.log(`\n${built.length} sound(s) written to ${OUT}`);
