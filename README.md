# Cargora

> **Cargora is a native parcel desk for Apple Silicon Macs that packs files into a checksummed parcel, checks every file before you accept it, and places the files without replacing anything by surprise, entirely offline.**

![Version](https://img.shields.io/github/v/release/davidprush/cargora?label=version)
![Platform](https://img.shields.io/badge/macOS-15%2B%20Apple%20Silicon-000000)
![Swift](https://img.shields.io/badge/Swift-6%20%7C%20SwiftUI-F05138)
![License](https://img.shields.io/github/license/davidprush/cargora)

![Cargora, Inspect tab in Dark, with the demo data](docs/screenshots/dark-02-inspect.png)

Current version: 1.0.4 (5).

## At a Glance

| Field | Value |
| --- | --- |
| Current Release | `v1.0.4` (build `5`) |
| Platform | macOS 15+ (Apple Silicon / `arm64` only) |
| Stack | Swift 6, SwiftUI (userland, no network, no sudo, no dependencies) |
| CLI Helper | None. `scripts/launch_check.sh` is a developer launch check |
| Local Data | `~/Library/Application Support/Cargora/` |
| License | MIT (see [LICENSE](LICENSE) and [NOTICE.md](NOTICE.md)) |

## Why Cargora

Moving a folder of files to another Mac by hand gives no proof that every file arrived unchanged, and copying over existing files can replace work without warning. Cargora packs files with a SHA-256 for each one, refuses to place anything until every checksum matches, and asks before replacing a file, keeping a backup so a placement can be undone. It is deliberately not a sync or transfer tool: it never sends a parcel, connects to another Mac or uses the internet, and it never runs or opens the files it handles.

## Features

- **Every file is checked.** A parcel lists the SHA-256 of each file, and nothing can be placed until all of them match.
- **Nothing is replaced silently.** When a file is already there, you see both checksums and choose Keep or Replace. Replaced files are backed up, so a placement can be undone.
- **Stays on this Mac.** No account, no telemetry and no network connection. You carry the parcel to the other Mac yourself.
- **Never runs anything.** Files are copied and compared, never opened.
- **Six tabs.** Pack, Inspect, Place, Routes, History and Settings.
- **Appearance choices.** System (the default, following macOS), Light, Dark, HUDdy or HUDdy Slate.

## Screenshots

The screenshots use the built-in demo data only, over a made-up desktop. System is the default theme and follows macOS.

| Pack (Dark) | Inspect (Light) |
| --- | --- |
| ![Pack, Dark](docs/screenshots/dark-01-pack.png) | ![Inspect, Light](docs/screenshots/light-02-inspect.png) |
| **Place (Dark)** | **History (Light)** |
| ![Place, Dark](docs/screenshots/dark-03-place.png) | ![History, Light](docs/screenshots/light-05-history.png) |
| **Settings (Light)** | |
| ![Settings, Light](docs/screenshots/light-06-settings.png) | |

## Requirements & Installation

A Mac with Apple Silicon and macOS 15 or later. Nothing else is installed, and no administrator password is needed.

### Download the DMG (Recommended)

1. Download `Cargora-1.0.4.dmg` and `SHA256SUMS` from the [latest release](https://github.com/davidprush/cargora/releases/latest). Check the download in the folder that holds both files:

   ```sh
   shasum -a 256 -c SHA256SUMS
   ```

2. Open the DMG and drag Cargora to Applications.
3. Open it. The app has an ad-hoc signature and is not notarized by Apple, so the first time macOS may refuse. Open System Settings, then Privacy & Security, and choose Open Anyway next to Cargora.

### Build from Source

On an Apple Silicon Mac, with Xcode and Swift 6.2 or later:

```sh
swift test
scripts/build_dmg.sh
```

There are no other packages to download. The script writes `Cargora.dmg` and `Cargora.dmg.sha256` to a folder named after the version, such as `dist-1.0.4`.

## Quick Start & Usage

1. Choose **Try it with demo files**. It adds three made-up parcels, one of them damaged on purpose. **Remove demo data** in Settings takes them away again.
2. On Pack, drop files or a folder on the window, check what was left out, and choose **Pack parcel**.
3. Move the parcel to the other Mac in the way you normally move files.
4. There, double-click the parcel or choose **Open parcel…**. When every file passes, choose **Place files…** and pick a folder.

Expected result: a sound parcel shows every file as passed on Inspect and unlocks **Place files…**. The damaged demo parcel lists its mismatch and keeps **Place files…** unavailable until the parcel is copied again from where it was packed.

### The tabs

| Tab | What it does |
| --- | --- |
| **Pack** | Copies the files you choose into a parcel, with a manifest and a SHA-256 for each file. A route and a note are optional. |
| **Inspect** | Checks every file: pass, mismatch, missing or extra. |
| **Place** | Compares the parcel with a folder you choose, then copies the files. Open only to a parcel that passed. |
| **Routes** | Optional labels such as Studio → Workshop. They are words only. |
| **History** | What was packed, checked and placed here, with undo for placements. |
| **Settings** | Appearance (System, Light, Dark, HUDdy or HUDdy Slate), where parcels are kept, and the demo data. |

### Keys

| Keys | What |
| --- | --- |
| ⌘1 to ⌘6 | The tabs |
| ⌘, | Settings |
| ⌘N | Add files to pack |
| ⌘O | Open a parcel |
| ⇧⌘P | Pack the parcel |
| ⌘R | Check the open parcel again |

### What a check proves

A pass means that every file is exactly the one listed in the parcel's manifest. It does not prove who made the parcel: someone who changes a file and rewrites the manifest as well makes a parcel that passes.

For that, compare the **parcel code**. It is the SHA-256 of the manifest, and it is shown where the parcel was packed and where it is checked. If the two codes match, it is the same parcel.

### What is left out when packing

- Files named like SSH keys, certificates, saved passwords or environment settings: `id_*`, `*.pem`, `*.p12`, `*.key`, `.env`, `.netrc` and others, and files that start like a private key. You can include one by hand after a question.
- Folders for private keys. These are not opened, and cannot be included.
- Links, Finder's own files, files that cannot be read, and cloud files that are not downloaded.

Everything left out is listed with its reason before you pack, except the `._` companion files that some drives keep beside each file. A secret in a file with an ordinary name cannot be recognised, so look at the list yourself.

### Placing and undoing

- Each file is checked again while it is copied. If anything fails part way, everything already done is put back.
- A file that changes after you compared it is not replaced.
- Placed files keep the mark macOS puts on downloads, so macOS still checks them when you open them.
- Undo removes the files Cargora added and puts back the ones it replaced. Files you changed since are left alone.

### The parcel format

A parcel is a folder whose name ends in `.cargora`. Finder shows it as one file on a Mac that has Cargora.

```text
Harbour release.cargora/
├── manifest.json      Name, note, labels, and the path, size and SHA-256 of each file
└── Files/             The files themselves
```

You can check a parcel without Cargora by running `shasum -a 256` on the files. A parcel is refused if its manifest holds an absolute path, a path with `..`, two paths that are the same file on a Mac, or a path into a folder for private keys. Links inside a parcel are never followed.

### Troubleshooting

| What you see | What to do |
| --- | --- |
| macOS will not open Cargora | System Settings, Privacy & Security, **Open Anyway** next to Cargora |
| A parcel did not pass | Copy it again from where it was packed. The problems list names each file |
| "Not a Cargora parcel" | Choose the folder that ends in `.cargora`, with `manifest.json` inside |
| A folder cannot be opened | Allow Cargora in System Settings, Privacy & Security, Files and Folders |
| A placement says CUT OFF | The Mac or the app stopped during a placement. Choose it in History and undo it |

### Known limits

- Links are left out, so an app or framework that relies on them does not survive packing. Pack its DMG or a zip instead.
- Empty folders, tags and other Finder details are not packed. Dates and whether a file can be run are.
- A parcel holds at most 20,000 files.
- Cargora is built for macOS 15 and later. So far it has been run on macOS 27 only.

## Architecture & Repository Layout

Cargora is a small SwiftPM package with three targets and no third-party dependencies. `CargoraCore` holds packing, manifests, checksums, placement, undo and saved data, and knows nothing about windows. `CargoraUI` draws the six tabs, and `CargoraApp` is the entry point.

```text
.
├── README.md              This file
├── CONTRIBUTING.md        How to propose changes
├── GROK_CONTEXT.md        Orientation notes for AI coding agents
├── CHANGELOG.md           Release history
├── LICENSE, NOTICE.md     MIT license and attribution
├── Package.swift          Swift package: three targets, no dependencies
├── Resources/             Info.plist and app resources
├── Sources/
│   ├── CargoraCore/       Parcels, manifests, SHA-256 checks, placing, undo, settings store
│   ├── CargoraUI/         The six tabs, appearance and the app model
│   └── CargoraApp/        Entry point
├── Tests/CargoraTests/    Packing, checking, placing, undo, saved data and tab layout
├── docs/screenshots/      Screenshots of the app
└── scripts/               build_dmg.sh, launch_check.sh and make_icon.swift
```

### Testing

`swift test` covers packing, checking, placing, undo, saved data and the layout of every tab. One group reads the source and fails if it finds code that would run a program, open a connection or read the clipboard. Set `CARGORA_RENDERS` to a folder to keep pictures of every tab.

`scripts/launch_check.sh path/to/Cargora.app` opens a built app with scratch data and gives it a made-up parcel. It checks that one window appears, with no network connection and no other program started.

## Configuration

Settings are changed in the app. `CARGORA_STORE` points the saved-data folder elsewhere and is used by tests and checks.

| Place | What |
| --- | --- |
| `~/Library/Application Support/Cargora/*.json` | Settings, routes and history |
| `~/Library/Application Support/Cargora/Parcels` | Your parcels, unless you choose another folder |
| `~/Library/Application Support/Cargora/Backups` | Earlier versions of files a placement replaced |
| `~/Library/Application Support/Cargora/Demo` | The demo data, while it is in use |
| `~/Library/Preferences/app.cargora.Cargora.plist` | The window's position and a few keyboard settings, kept by macOS |

Only your user can open the first folder. Nothing is encrypted, and parcels are not either. Backups stay until you undo the placement or clear the history.

### What Cargora will not do

- It never sends a parcel, connects to another Mac or uses the internet. If you choose a folder on a network drive, macOS does that copying.
- It never runs or opens a file it packs or places. **Show in Finder** only points to it.
- It never opens folders that hold private keys, such as `.ssh` and `.gnupg`, and never writes to them.
- It never reads the clipboard, and it adds nothing to the menu bar.

### Remove Cargora

Quit it, drag it to the Trash, then delete `~/Library/Application Support/Cargora` and `~/Library/Preferences/app.cargora.Cargora.plist`. Parcels in that folder go with it.

## Contributing

Issues and pull requests are welcome. See [CONTRIBUTING.md](CONTRIBUTING.md) for coding standards, test requirements, and privacy rules. Notes for AI coding agents are in [GROK_CONTEXT.md](GROK_CONTEXT.md).

## Roadmap & Acknowledgments

- **History:** see [CHANGELOG.md](CHANGELOG.md) for 1.0.0 through 1.0.4.
- **Acknowledgments:** Cargora uses Apple's system frameworks only and bundles no third-party code. See [NOTICE.md](NOTICE.md).

## License

Licensed under the [MIT License](LICENSE). See also [NOTICE.md](NOTICE.md).
