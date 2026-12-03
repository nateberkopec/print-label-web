# print-label-web

A small Sinatra web app for printing text and image labels on a Brother PT-P900W over TCP port 9100.

## Features

- **Live 1-bit preview** rendered at exact 360 DPI tape height, showing physical length in millimeters
- **Text labels** with batch printing (one label per line, auto-cut between labels) and curated fonts including Japanese (`Hiragino Sans` / `Noto Sans CJK JP`)
- **Image upload** (PNG, JPEG, WebP, GIF, SVG) with automatic aspect-preserving resize to the selected tape width, Atkinson / Floyd-Steinberg dithering or sharp threshold, darkness control, and invert
- **Direct Brother PT-P900W raster TCP protocol** (no external printer binary required)
- **API-compatible `POST /print`** endpoint matching `print-label --listen`

## Local development

Requires `libvips` (`brew install vips` on macOS) and Ruby 4.0 via `mise`.

```bash
mise deps
mise run serve
```

Then open <http://127.0.0.1:4567>.

To iterate on the UI without sending jobs to the physical printer:

```bash
PRINTER_DRY_RUN=1 mise run serve
```

### Tests and linters

```bash
mise run test
mise run lint
```

## Homelab deployment

Pushes to `main` publish `ghcr.io/nateberkopec/print-label-web:main` through the [homelab-app](https://github.com/nateberkopec/homelab-app) workflow, which checks the contract in `homelab.json` first. Homelab deploys new images within about 5 minutes.
