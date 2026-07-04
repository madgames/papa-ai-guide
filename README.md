# RMX Studio Pro

A simple, clean sample-prep app for the **AlphaTheta RMX-IGNITE**, built with
SwiftUI. Free and open-source tools only — no paid software required.

> **Status: Stage 1** — sample browsing & preview.
> Later stages will add batch conversion (ffmpeg), smart tagging, and
> RMX-IGNITE bank export.

## What it does (Stage 1)

- **Open a folder** of audio samples (WAV, AIFF, MP3, M4A/AAC, FLAC, CAF)
- **Clean sample list** with name, format, duration, and file size
- **Play / stop preview** — click the ▶ button, double-click a row, or press
  Space with a sample selected
- **Waveform display** with a live playhead while previewing
- **Rename files safely** — never overwrites, keeps the extension, refuses
  bad characters
- **Reveal in Finder** — right-click any sample

Your original files are never modified except when *you* rename one.
Nothing is ever deleted or overwritten.

## Requirements

- A Mac running **macOS 13 Ventura or newer**
- Apple's free **Command Line Tools** (one-time install)

## Install & run (2 steps)

**Step 1 — install Apple's build tools** (skip if you already have Xcode or
have done this before). Open **Terminal** (Applications → Utilities →
Terminal) and paste:

```bash
xcode-select --install
```

Click **Install** in the dialog that appears and wait for it to finish.

**Step 2 — run the app.** In Terminal, `cd` into this folder and run:

```bash
./run.sh
```

The first build takes a minute or two; after that it launches in seconds.
The app window opens automatically. To quit, press **⌘Q** or close the
window.

> If Terminal says "permission denied", run `chmod +x run.sh` once, then
> `./run.sh` again.

## How to use

1. Click **Open Folder** (or press **⌘O**) and pick any folder containing
   audio samples.
2. Click a row to select it — the waveform appears at the bottom.
3. Click the ▶ icon (or double-click the row) to preview; click again to
   stop.
4. Right-click a row for **Rename…** and **Reveal in Finder**.

## Troubleshooting

| Problem | Fix |
|---|---|
| `swift: command not found` | Run `xcode-select --install`, then retry |
| Window doesn't appear | Check the Dock — click the RMX Studio Pro icon |
| A file won't play | It may be corrupt or an unsupported codec — this will be flagged properly in Stage 2 |
| "No audio files found" | The folder has no WAV/AIFF/MP3/M4A/FLAC/CAF files at its top level (subfolders aren't scanned yet) |

## Roadmap

- **Stage 2** — batch convert to RMX-safe WAV (ffmpeg), loudness normalise,
  trim silence, fades, clipping detection, broken-file rejection.
  Originals are kept; processed files go to a separate output folder.
- **Stage 3** — auto-tagging (type, mood, energy 1–10), search & filter.
- **Stage 4** — RMX-IGNITE bank export, CSV inventory, import guide.
