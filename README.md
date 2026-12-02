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

Merging to `main` runs CI on the self-hosted `print-label-web-ci` runner, builds and pushes `ghcr.io/nateberkopec/print-label-web` (`linux/arm64`), and dispatches `print-label-web-deploy` to `nateberkopec/homelab` with the immutable image digest.

To finish wiring the homelab side (once your current `homelab` branch is merged):

1. Add a `print-label-web-ci` runner entry in `homelab/tofu/nomad/github-runners.tf` (`inject_infra_secrets = false`) and store its GitHub App credentials in Nomad Variables.
2. Copy `deploy/print-label-web.nomad.hcl` to `homelab/tofu/nomad/jobs/print-label-web.nomad.hcl` and add its `nomad_job` resource.
3. Expose `svc:labels` (`tailscale serve --service=svc:labels --bg --https=443 http://$ts_ip:4567`) in `homelab/nix/hosts/home-vm/configuration.nix` and grant `autogroup:member` `tcp:443` to `svc:labels` in `homelab/tofu/tailscale/policy.hujson`.
4. Add `deploy-print-label-web.yml` in `homelab/.github/workflows/` (mirroring `deploy-gtd-next.yml`) and set `HOMELAB_DISPATCH_TOKEN` in this repository's Actions secrets.
