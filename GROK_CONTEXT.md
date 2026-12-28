# GROK_CONTEXT.md — Cargora

Public-safe orientation notes for AI coding agents and future maintainers. Start with [README.md](README.md).

## What this is

Cargora is a native parcel desk for macOS 15+ on Apple Silicon. It packs files into a `.cargora` parcel with a SHA-256 for each file, checks a parcel, and places files without silent replacement. Current public release: `v1.0.4` (build `5`). Repository: https://github.com/davidprush/cargora

## Entrypoints

| Entrypoint | Path | Notes |
| --- | --- | --- |
| App | `Sources/CargoraApp/` | Product `Cargora` |
| DMG | `scripts/build_dmg.sh` | Writes `Cargora.dmg` in `dist-<version>` |
| Launch check | `scripts/launch_check.sh` | Opens a built app with scratch data |
| Icon | `scripts/make_icon.swift` | Builds the app icon |

## Module map

| Module | Job |
| --- | --- |
| `CargoraCore` | Parcels, manifests, SHA-256 checks, placing, undo, settings store |
| `CargoraUI` | Six tabs (Pack, Inspect, Place, Routes, History, Settings), appearance, app model |
| `CargoraApp` | Entry point |

## Build and test

```sh
swift test
scripts/build_dmg.sh
scripts/launch_check.sh path/to/Cargora.app
```

## Invariants

- Nothing can be placed until every file in the parcel matches its SHA-256.
- Existing files are never replaced without a choice. Replaced files are backed up so a placement can be undone.
- A failed placement is rolled back.
- Cargora never uses the network, never runs or opens packed files, never reads the clipboard, and never opens private-key folders such as `.ssh` and `.gnupg`.
- A manifest with an absolute path, `..`, duplicate paths or a path into a private-key folder is refused.
- No third-party dependencies.

## Theme lock

The interface design, including blurred transparency, is established. Rearranging elements for logical flow is allowed. Do not change the color palette, which sections and elements are displayed, or the interface background. System is the default appearance and follows macOS light or dark; Light, Dark, HUDdy and HUDdy Slate are choices.

## Local data

- `~/Library/Application Support/Cargora/` settings, routes, history, `Parcels/`, `Backups/`, `Demo/`.
- `~/Library/Preferences/app.cargora.Cargora.plist` window position.
- `CARGORA_STORE` overrides the store folder for tests. `CARGORA_RENDERS` keeps tab pictures from tests.

## Non-goals

- No sending, syncing or network transfer of parcels.
- No encryption of parcels.
- No sudo or administrator password.

## Documentation rules

- README follows Unified Native macOS README Standard v2. Keep 4 to 6 curated screenshots.
- Never publish private paths, account names, real hostnames, addresses or tokens.
- Keep [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md) intact, including the note about interface parts shared with Portora.
