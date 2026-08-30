# Lemo

A beautiful, open-source **SwiftUI GUI** for [Mole](https://github.com/tw93/mole) — the Mac cleanup & optimization CLI.

Lemo is a thin, native front-end that shells out to the free open-source `mo` binary and renders its machine-readable output as a polished macOS app.

> Requires [Mole](https://github.com/tw93/mole) installed: `brew install mole`

## Features

- **Dashboard** — live system health, CPU / memory rings, and per-volume usage (`mo status --json`).
- **Disk Analyzer** — drill into folders to find what's eating space (`analyze-go -json`).
- **Clean** — safe dry-run preview of what Mole would reclaim (`mo clean --dry-run`).

## Architecture

```
SwiftUI views  ──▶  MoleService  ──▶  mo / analyze-go  (JSON / text)
```

- `MoleService` discovers the Mole binaries (Homebrew paths + symlink resolution),
  runs them via `Process`, and decodes the JSON into `Codable` models.
- No cleaning is ever performed without an explicit action; the app defaults to
  read-only status and analysis.

## Build & Run

```bash
swift build
swift run
```

Requires macOS 14+, Swift 6+ (Xcode 16+).

## Status

Early scaffold. Read-only dashboard and analyzer are wired to live Mole output;
destructive `clean` apply is intentionally not yet driven from the GUI.

## License

MIT
