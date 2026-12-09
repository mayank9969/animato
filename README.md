# Three industries · Reel preview

Preview the finished 24.8-second vertical Reel and download the upscaled 2160 × 3840 MP4 locally. The three fictional website concepts and AI-generated artwork are in `industries/`; the voiceover is synthetic.

## Watch and download locally

From the repository root, start a static server with Python 3:

```powershell
py -m http.server 8000 --bind 127.0.0.1
```

Open <http://localhost:8000/preview/>. The page has a **Download Reel · MP4** button. The video is already rendered; no packages are needed to preview it. Press Ctrl+C in the terminal to stop the server.

## Editable animation

`industries/render.py` contains the editable source; `industries/README.md` describes how to re-render. The source photos are AI-generated; the export is upscaled rather than native 2K. The end card asks for a comment but does not set up a link or automated reply.
