# Audio provenance — RAGDOLL CRASH LAB

Every sound in this folder is **original to this repository**. Nothing is sampled, borrowed, or
downloaded: `tools/gen-audio.mjs` synthesises each file from oscillators, filtered noise and
envelopes, writes a 16-bit mono WAV, and encodes it to Ogg Vorbis with ffmpeg.

| File | Length | What it is |
|---|---:|---|
| `music.ogg` | 16.07 s | The background loop. 120 BPM, 8 bars, C–Am–F–G, two passes of a four-bar melody. |
| `blast.ogg` | 1.05 s | Cannon blast |
| `hiss.ogg` | 0.55 s | Pressure release before the blast |
| `crate.ogg` | — | Crate impact |
| `pin.ogg` | — | Pin deck struck |
| `sign.ogg` | — | Final sign breaking |
| `thud.ogg` | — | Dummy meets the ground |
| `coins.ogg` | — | Coin tally |
| `click.ogg` | — | UI click |
| `upgrade.ogg` | — | Upgrade installed |
| `good.ogg` | — | A shot that connected |
| `best.ogg` | — | New personal best |
| `whistle.ogg` | — | Airborne whistle |
| `audition-all.ogg` | — | Every effect in a row, for listening to the set at once |

Regenerate any of them with:

```bash
node tools/gen-audio.mjs            # everything
node tools/gen-audio.mjs music      # just the loop
```

## Licensing

The source in `tools/gen-audio.mjs` and the generated `.ogg` files are **project-owned**, covered by
the repository's own licence (MIT). There is no third-party audio, no Creative Commons sample, and no
Roblox library asset. ffmpeg is used only as a build-time encoder and is not redistributed.

## The music loop, specifically

The loop is built so that its **first and last sample are both zero** and the musical material spans
exactly 16.000 s. That matters because Vorbis is only sample-accurate in the middle of a stream: the
encoder prepends ~1024 samples of priming and pads the tail, so a naive 16 s render decodes as
16.02 s and no longer joins itself. Two things fix that, and both are asserted by
`tools/run-scoring-tests.mjs`:

1. **Absolute phase.** Every sustained voice evaluates `sin(2πft)` from `t` rather than accumulating
   a phase, and its frequency is rounded to a whole number of cycles per 16 s. A phase accumulator
   does not return to where it started after one loop, which clicks.
2. **A silent lead-in and tail.** The file carries 50 ms of silence before the music and the encoder's
   padding lands on it, so the decoded stream starts and ends on zero and the loop is seamless.

There is **no fade baked into the file.** Fading is the game's job (`Sfx.musicStep`), because a fade
in the asset would make muting, ducking and volume changes impossible to get right.

## Configuration status — the four states, stated honestly

| State | Meaning | Status here |
|---|---|---|
| **A** | Source audio exists in the repository | **DONE** — `assets/audio/music.ogg`, 16.07 s, verified seamless by the test suite |
| **B** | Uploaded to the creator's account and permitted for this experience | **NOT DONE — no upload tooling or account access in this environment** |
| **C** | `Config.Audio.music.id` holds a real `rbxassetid://` | **NOT DONE** — left empty on purpose. It is never filled with a guessed or borrowed id |
| **D** | Successfully heard in Studio | **NOT DONE — no Studio, so playback is PENDING** |

### Exact steps to reach C and D

1. Open the experience in Studio.
2. **View → Asset Manager → Audio → Upload**, and upload `assets/audio/music.ogg` (plus the 13 effect
   files if you want the effects too). Roblox requires Ogg Vorbis, which is what these are.
3. For each upload, copy the **Asset ID** (a number).
4. Paste them into `src/ReplicatedStorage/CrashLab/Config.lua`:

   ```lua
   Config.Audio = {
       enabled = true,                    -- flip this LAST
       sfx = {
           blast = "rbxassetid://<id>",   -- and so on for each cue
           ...
       },
       music = {
           id = "rbxassetid://<music id>",
           ...
       },
   }
   ```

5. Save, then **Home → Play**. The loop starts as soon as the HUD appears.

**Permissions.** Because the audio is uploaded by the owner of this experience, it is automatically
usable in it. If you upload to a group, make sure the experience is owned by the same group. Nothing
else is needed — no "experience permissions" dialog appears for your own uploads.

**Until step 4 is done** the game is silent by design and says so: the help panel reads
`Sound: off (14/14 effects need upload)` from `Sfx.summary()`, and the server output logs one
warning. It does **not** substitute a library id, and it does **not** claim to have audio.
