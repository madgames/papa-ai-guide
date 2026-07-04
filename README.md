# RMX Studio Pro

A simple, clean sample-prep app for the **AlphaTheta RMX-IGNITE**, built with
SwiftUI. Free and open-source tools only — no paid software required.

> **Status: Stage 2** — sample browsing & preview + batch processing.
> Later stages will add smart tagging and RMX-IGNITE bank export.

## What it does

**Browse & preview (Stage 1)**

- **Open a folder** of audio samples (WAV, AIFF, MP3, M4A/AAC, FLAC, CAF) —
  all subfolders are scanned automatically
- **Clean sample list** with name, folder, format, duration, and file size
- **Play / stop preview** — click the ▶ button, double-click a row, or press
  Space with a sample selected
- **Waveform display** with a live playhead while previewing
- **Rename files safely** — never overwrites, keeps the extension, refuses
  bad characters
- **Reveal in Finder** — right-click any sample

**Batch processing (Stage 2)** — click **Process All** in the toolbar:

- **Converts everything to RMX-safe WAV** (44.1 kHz / 16-bit stereo by
  default; 48 kHz and 24-bit available)
- **Normalises loudness** (EBU R128 loudnorm, −14 LUFS default) so all your
  pads hit at a consistent level
- **Trims leading/trailing silence** (keeps a natural 50 ms breath)
- **Adds short fades** (5 ms in / 15 ms out) to kill clicks at sample edges
- **Detects clipping** in the originals and flags those files
- **Rejects broken files** instead of exporting garbage
- Writes a **`report.csv`** listing every file's outcome

Safety rules, always:

- Your **originals are never modified, deleted, or overwritten**
- Output goes to `RMX Processed/<date & time>/` inside your sample folder —
  every run gets its own dated folder, so **previous runs are your backups**
- Subfolder structure is mirrored in the output
- The app never re-lists the `RMX Processed` folder as source material

## Requirements

- A Mac running **macOS 13 Ventura or newer**
- Apple's free **Command Line Tools** (one-time install)
- **ffmpeg** (free, open source) — only needed for batch processing:
  `brew install ffmpeg`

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
   audio samples — subfolders are included automatically.
2. Click a row to select it — the waveform appears at the bottom.
3. Click the ▶ icon (or double-click the row) to preview; click again to
   stop.
4. Right-click a row for **Rename…** and **Reveal in Finder**.

**Batch processing:**

1. Install ffmpeg once: open Terminal and run `brew install ffmpeg`
   (get Homebrew first from [brew.sh](https://brew.sh) if you don't have it —
   both are free).
2. Click **Process All** in the toolbar.
3. Check the options (the defaults are right for RMX-IGNITE) and click
   **Start**.
4. When it finishes, click **Open Output Folder**. Your clean WAVs are in
   `RMX Processed/<date & time>/`, along with `report.csv` describing what
   happened to every file.

## Troubleshooting

| Problem | Fix |
|---|---|
| `swift: command not found` | Run `xcode-select --install`, then retry |
| Window doesn't appear | Check the Dock — click the RMX Studio Pro icon |
| "ffmpeg … was not found" | Run `brew install ffmpeg` in Terminal, then click Process All again |
| A file won't play | It may be corrupt — run Process All and check `report.csv`; broken files are listed as REJECTED |
| "No audio files found" | The folder (and its subfolders) has no WAV/AIFF/MP3/M4A/FLAC/CAF files |
| A sample sounds too quiet/loud after processing | Change target loudness (−12 louder / −16 quieter) and run again |

## Roadmap

- **Stage 3** — auto-tagging (type, mood, energy 1–10), search & filter.
- **Stage 4** — RMX-IGNITE bank export, CSV inventory, import guide.
