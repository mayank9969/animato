# The Balcony Hostage Shakedown — work in progress

Run `npm install` and `npm run dev`. `npm run build` verifies the production build. Illustrated storyboard and coverage images are in `public/scenes`; character reference is in `public/assets`. Dialogue, timing, subtitles, written shot list and assembled board are in `production`, mirrored under `public/production`. The deterministic cut list is `src/coverage.js` and `production/coverage.json`.

The viewer contains all twelve English dialogue clips in `public/audio`, synthesized with two distinct user-selected voices (not human recordings). EN and HI playback use separate time-aligned synthetic voice clips. The English preview is 63.5 seconds; the Hinglish preview is approximately 69.22 seconds to fit the longer takes. The first EN cue extends to 5.43 seconds and cue two starts at 5.55 to avoid overlap. Music and Foley are not provided.

## Camera and mouth study
When a speaker is visible, `src/camera.js` reframes the underlying illustrated still toward the speaker. Object inserts focus on the fob, closed laptop or car. These are 2D crops and cuts, **not animated 3D cameras**. Image positions and lip patches transform together; captions stay fixed in the viewport.

Thirteen character setups use feathered illustrated mouth patches, with placement in `src/lip-patches.json`; `production/lip-art/build_patches.py` rebuilds them from `public/lips/*-open.png` (requires Pillow). EN mouth poses follow approximate, audio-aligned phoneme timings. The available illustrated mouth poses remain limited, and fractional blending is avoided to reduce double-mouth ghosting. HI mouth motion follows an audio-volume envelope; it is not phoneme-aligned. Object inserts and off-screen speakers have no visible mouths. Some base paintings have open mouths; closed patches are held in silent gaps where a suitable patch exists. Independently generated patch alignment and speaker framing remain provisional and may require correction.

This is **not full character animation**: bodies, hands and cameras do not move continuously, and the existing images are not articulated rigs. The finale's staging does not clearly show Leo entering the apartment. A proper production needs layered character art, articulated controls, audio-aligned phoneme/viseme timing and full continuity QA. The spoken insurance, weight and vehicle claims are fictional, not advice.

## English lip timing revision
The English clips now have approximate phone timings aligned against the locked script using PocketSphinx; regenerate `src/english-phones.json` with `production/lip-art/align_english.py` (requires `pocketsphinx` and `miniaudio`). Mouth poses use those timings instead of audio loudness. Eight setups also have a separately illustrated rounded pose. These are still only a few replacement mouth drawings per view, not phoneme-perfect or fully rigged facial animation; alignment can contain errors, rounded poses do not exist for every view, and Hindi mouth timing remains approximate. Object inserts do not show a mouth.

The shot 05, 07 and 11 mouth masks were re-centered and enlarged after inspection showed partial old mouths remaining underneath. Shot 07 now has a distinct closed pose, and all three have rounded poses. The viseme mapping in `src/visemes.js` selects the rounded shape for English R as well as rounded vowels; timing remains approximate and is not a substitute for a fully rigged performance.

## Download the current storyboard as video
The **Download EN MP4** and **Download Hinglish MP4** buttons download separate prepared voiced storyboards at 720 × 1280 and 30 fps. The result is a still-image preview with approximate mouth poses, not a finished animated film.

## Render from a GitHub clone
The files required for `production/render_storyboard.py` are tracked: `public/scenes/`, `public/lips/patches/`, `public/audio/`, the timing JSON files in `src/`, and `production/coverage.json`. Large raw AI image edits under `public/lips/` are local-only and excluded from Git; the prebuilt lip patches used by the renderer are included. Rebuilding patches from the original image edits requires those separate local-only originals.

```sh
python -m pip install -r production/requirements-render.txt
python production/render_storyboard.py
```

The output is `deliverables/balcony-storyboard-english.mp4`. The project files and voice assets remain necessary; the renderer is not standalone. On Windows, use `py` instead of `python` if needed.


## Hinglish voice track
The HI selector now plays 12 natural-language synthetic Hinglish clips with two selected voices; these are not human recordings. The original exact Hinglish text is preserved. The HI timeline is approximately 69.22 seconds, extended to fit the recorded takes without acceleration or overlapping lines. The final Gary and Leo takes were generated as two combined clips and split in silent gaps; `hi-09-11-combined.mp3` and `hi-10-12-combined.mp3` remain as source backups. Mouth movement follows each HI clip’s volume envelope, not phoneme alignment. Pronunciation and expressive delivery have not been human-reviewed. A separate Hinglish MP4 is available from its own button and from the GitHub clone.


To recreate the Hinglish MP4 locally from the cloned project, run `python production/render_storyboard.py --language hi`; the file is `deliverables/balcony-storyboard-hinglish.mp4`. The two character voices are synthetic and the pictures are storyboard stills with approximate mouth movement.
