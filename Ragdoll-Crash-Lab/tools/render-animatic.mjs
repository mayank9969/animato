#!/usr/bin/env node
/**
 * Renders the Crash Lab cutscene animatic to MP4.
 *
 * Why this exists: `npx hyperframes render` injects the @hyperframes/core runtime from a CDN at
 * render time, and that host is blocked in this environment. So the frame capture is done here
 * instead, the way the HyperFrames writer does it: every composition registers a paused GSAP
 * timeline on `window.__timelines`, and because the timelines are deterministic we can seek to
 * any exact time and screenshot. ffmpeg then encodes the frames and mixes the voice tracks.
 *
 * Usage:
 *   node tools/render-animatic.mjs
 *
 * Requirements:
 *   - a Chromium/Chrome binary; set CHROME_PATH (default: playwright's bundled chromium)
 *   - ffmpeg on PATH (for the encode)
 *   - a static server for cutscenes/crashlab on 127.0.0.1:8899 (the script starts one itself)
 *   - playwright-core installed (npm i -D playwright-core), or PLAYWRIGHT_PATH pointing at it
 *
 * The timeline below must stay in sync with cutscenes/crashlab/index.html.
 */
import { createServer } from 'node:http';
import { readFile, mkdir, rm } from 'node:fs/promises';
import { existsSync } from 'node:fs';
import { spawn, execFileSync } from 'node:child_process';
import { extname, join, resolve } from 'node:path';
import { fileURLToPath } from 'node:url';

const PROJECT = resolve(fileURLToPath(new URL('../cutscenes/crashlab', import.meta.url)));
const PORT = 8899;
const FPS = 24;
const FRAME_DIR = join(PROJECT, '.hyperframes', 'frames');
const OUT = join(PROJECT, 'out', 'crashlab-animatic.mp4');

/** Must match index.html: [composition id, file, start, end] */
const SEGMENTS = [
  ['sceneA', 'compositions/scene-a.html', 0.0, 6.0],
  ['gapB', 'compositions/gap-b.html', 6.0, 6.5],
  ['sceneB', 'compositions/scene-b.html', 6.5, 13.5],
  ['gapC', 'compositions/gap-c.html', 13.5, 14.0],
  ['sceneC', 'compositions/scene-c.html', 14.0, 22.0],
];

/** The three voice cues: [file, offset in seconds] */
const VOICES = [
  ['audio/vo-tech-a.mp3', 0.45],
  ['audio/vo-announcer-b.mp3', 6.8],
  ['audio/vo-announcer-c.mp3', 14.9],
];

const MIME = {
  '.html': 'text/html; charset=utf-8',
  '.css': 'text/css; charset=utf-8',
  '.js': 'text/javascript; charset=utf-8',
  '.mjs': 'text/javascript; charset=utf-8',
  '.json': 'application/json; charset=utf-8',
  '.mp3': 'audio/mpeg',
  '.png': 'image/png',
};

function startServer() {
  const server = createServer(async (req, res) => {
    try {
      const url = new URL(req.url ?? '/', `http://127.0.0.1:${PORT}`);
      const rel = decodeURIComponent(url.pathname).replace(/^\/+/, '') || 'index.html';
      const file = join(PROJECT, rel);
      if (!file.startsWith(PROJECT)) {
        res.writeHead(403).end('forbidden');
        return;
      }
      const body = await readFile(file);
      res.writeHead(200, { 'Content-Type': MIME[extname(file)] ?? 'application/octet-stream' });
      res.end(body);
    } catch {
      res.writeHead(404).end('not found');
    }
  });
  return new Promise((ok) => server.listen(PORT, '127.0.0.1', () => ok(server)));
}

async function loadChromium() {
  const candidates = [
    process.env.PLAYWRIGHT_PATH,
    'playwright-core',
    'playwright',
  ].filter(Boolean);
  for (const c of candidates) {
    try {
      const mod = await import(c);
      return mod.chromium ?? mod.default?.chromium;
    } catch {
      /* try the next candidate */
    }
  }
  throw new Error(
    'playwright-core (or playwright) is required. Install it with: npm i -D playwright-core',
  );
}

async function main() {
  const server = await startServer();
  const chromium = await loadChromium();
  const browser = await chromium.launch({
    executablePath: process.env.CHROME_PATH || undefined,
    args: ['--no-sandbox', '--disable-dev-shm-usage'],
  });

  await rm(FRAME_DIR, { recursive: true, force: true });
  await mkdir(FRAME_DIR, { recursive: true });

  const page = await browser.newPage({ viewport: { width: 1920, height: 1080 } });
  const pageErrors = [];
  page.on('pageerror', (e) => pageErrors.push(String(e)));

  let frame = 0;
  for (const [id, file, start, end] of SEGMENTS) {
    await page.goto(`http://127.0.0.1:${PORT}/${file}`, { waitUntil: 'load' });
    await page.waitForTimeout(1200);
    const ready = await page.evaluate((key) => Boolean(window.__timelines?.[key]), id);
    if (!ready) throw new Error(`${file} never registered window.__timelines["${id}"]`);

    const count = Math.round((end - start) * FPS);
    for (let i = 0; i < count; i++) {
      await page.evaluate(
        ([key, t]) => {
          window.__timelines[key].pause(t);
        },
        [id, i / FPS],
      );
      await page.waitForTimeout(45);
      await page.screenshot({
        path: join(FRAME_DIR, `f${String(frame).padStart(5, '0')}.png`),
        timeout: 20000,
      });
      frame += 1;
    }
    console.log(`${id}: ${count} frames`);
  }

  await browser.close();
  server.close();

  if (pageErrors.length > 0) {
    throw new Error(`page errors during capture:\n${pageErrors.join('\n')}`);
  }

  // ---- encode: frames -> h264, voices delayed to their cues and mixed ----
  const audioInputs = [];
  VOICES.forEach(([file], i) => audioInputs.push('-i', join(PROJECT, file)));
  const delays = VOICES.map(([, offset], i) => {
    const ms = Math.round(offset * 1000);
    return `[${i + 1}:a]adelay=${ms}|${ms}[a${i + 1}]`;
  });
  const mixIns = VOICES.map((_, i) => `[a${i + 1}]`).join('');
  const filter = [
    ...delays,
    `${mixIns}amix=inputs=${VOICES.length}:dropout_transition=0,apad,volume=2.2,alimiter=limit=0.95[aout]`,
  ].join(';');

  await mkdir(join(PROJECT, 'out'), { recursive: true });
  execFileSync(
    'ffmpeg',
    [
      '-y',
      '-framerate', String(FPS),
      '-i', join(FRAME_DIR, 'f%05d.png'),
      ...audioInputs,
      '-filter_complex', filter,
      '-map', '0:v',
      '-map', '[aout]',
      '-c:v', 'libx264',
      '-pix_fmt', 'yuv420p',
      '-crf', '18',
      '-preset', 'medium',
      '-movflags', '+faststart',
      '-c:a', 'aac',
      '-b:a', '160k',
      '-t', '22',
      OUT,
    ],
    { stdio: 'inherit' },
  );

  console.log(`wrote ${OUT} (${frame} frames @ ${FPS} fps)`);
  console.log(`verify: ffmpeg -i ${OUT}   # expect 22 s, 1920x1080, one audio stream`);
}

if (!existsSync(PROJECT)) {
  console.error(`project not found: ${PROJECT}`);
  process.exit(1);
}
if (!existsSync(join(PROJECT, 'index.html'))) {
  console.error(`not a HyperFrames project: ${PROJECT}`);
  process.exit(1);
}

await main().catch((err) => {
  console.error(String(err?.stack ?? err));
  process.exit(1);
});
