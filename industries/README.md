# Three industries, three moods

A 24.8-second reel featuring original fictional SaaS, real-estate, and video-game website concepts. Cinematic hero art, typography, mockups, and transitions are editable via `render.py`. The final end card asks viewers to comment PROMPT; no link or automated comment response is included.

The current cut has shortened narration pauses and no added click or percussion sounds. The current video is `output/three-industries-cinematic-2k.mp4`. It is 2160 × 3840 at 30 fps, upscaled from 1080 × 1920 rendered frames; the imagery was also super-resolved to 2048 pixels wide. Neither the video nor image upscales are native 2K detail. Artwork is AI-generated, and the voice is synthetic. The earlier reel is kept in the same output directory.

Render with `python -m pip install Pillow imageio-ffmpeg`, then `python industries/render.py`. To regenerate the cinematic 2K image assets, install `opencv-contrib-python-headless==4.11.0.86` and run `python industries/upscale_cinema.py`. The FSRCNN model is from https://github.com/Saafke/FSRCNN_Tensorflow (Apache 2.0); licenses for model and typefaces are included.

The revised cut replaces the SaaS visual with a new photographic hero, adds longer eased website slides and a softer end-card transition, and restores the previously selected synthetic voice. The SaaS photo is AI-generated and upscaled; it is not a real photograph. Run `upscale_cinema.py` to rebuild its 2K asset alongside the other cinematic artwork.
