# Lemo

A beautiful, open-source **SwiftUI GUI** for [Mole](https://github.com/tw93/mole) — the Mac cleanup & optimization CLI.

Lemo is a thin, native front-end that shells out to the free open-source `mo` binary and renders its machine-readable output as a polished macOS app. It never deletes anything itself — destructive actions are handed off to Mole's own interactive tool in Terminal, where you stay in control.

> Requires [Mole](https://github.com/tw93/mole) installed: `brew install mole`

## Features

- **Dashboard** — live system health with a **Live** mode that streams metrics
  (`mo status --watch`): rolling CPU chart, per-core bars, health/CPU/memory
  rings, and per-volume usage.
- **Disk Analyzer** — drill into folders to find what's eating space
  (`analyze-go -json`), in either a **list** or a **squarified treemap** view.
- **Clean** — dry-run preview of reclaimable caches/logs/leftovers, with a
  one-click hand-off to run the real cleanup in Terminal.
- **Purge** — same flow for old project build artifacts (`node_modules`, `target`, …).
- **History** — past cleanup sessions with reclaimed space and per-action stats
  (`mo history --json`).

## Architecture

```
SwiftUI views  ──▶  MoleService  ──▶  mo / analyze-go   (JSON · NDJSON · text)
```

- `MoleService` discovers the Mole binaries (Homebrew paths + symlink
  resolution), runs them via `Process`, and decodes the output into `Codable`
  models. It exposes one-shot JSON, an NDJSON `AsyncThrowingStream` for live
  metrics, dry-run text previews, and a Terminal hand-off for interactive
  commands.
- The app defaults to read-only status and analysis; nothing is deleted without
  an explicit action that opens Terminal.

### Notes on Mole's interface

- `mo status --json` / `--watch` — clean JSON / NDJSON, used directly.
- `mo analyze` forces a TTY, so Lemo calls the underlying `analyze-go -json`.
- `mo clean` / `mo purge` have no JSON and their real runs are interactive
  (sudo) TUIs — Lemo shows the `--dry-run` text preview and hands the real run
  to Terminal.

## Build & Run

```bash
swift build
swift run
```

Requires macOS 14+, Swift 6+ (Xcode 16+).

## License

MIT
