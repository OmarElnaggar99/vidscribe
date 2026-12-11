# Vidscribe 🎬➡️📝

**An audio-first, quota-saving Antigravity skill for distilling large video folders on Windows into structured study notes—without `HTTP 400 INVALID_MEDIA` errors, stream timeouts, or wasted AI quota.**

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%2F11-0078D6.svg)]()
[![Zero External Deps](https://img.shields.io/badge/Dependencies-Zero%20(Built--in%20WinRT)-brightgreen.svg)]()

---

## Why Vidscribe?

Directly feeding raw `.m4v`, `.wmv`, or large `.mp4` recordings to multimodal AI models hits payload limits (`HTTP 400 INVALID_MEDIA`), causes `5m` stream timeouts, and burns expensive Pro/Flash quota on redundant video frames.

**Vidscribe** flips the workflow to **Audio-First + Selective Visual Fallback**:
1. **Zero-dependency local extraction:** Uses built-in Windows WinRT `MediaTranscoder` (`PowerShell 5.1`) to extract lightweight `.m4a` audio (`~0.7 MB/min`)—no `ffmpeg`, `python`, or `uv` required.
2. **One-pass chunking:** Automatically splits long videos directly from source into `10–12 min` (`~7–8.5 MB`) `.m4a` chunks (avoiding corrupted AAC headers from `.m4a` re-trimming and avoiding high overhead from tiny 5-min chunks).
3. **Bounded `Flash` analysis:** Processes `1 chunk` per subagent/workflow call so payloads stay under `10 MB` and never hit stream idle timeouts.
4. **Selective VGA visual trims:** Only extracts compressed `3 fps` VGA `.mp4` clips (`-StartSec`/`-StopSec`) for truly silent demos, noisy hardware clips, or tiny UI tables that audio alone cannot explain.
5. **Clean output & housekeeping:** Generates structured `00_<Topic>_Study_Notes.md`, renames raw videos descriptively (preserving chronological prefixes + CSV log), updates study indexes, and deletes all temporary scratch media.

---

## Repository Structure

```text
vidscribe/
├── SKILL.md                   # Antigravity skill instructions & workflow
├── scripts/
│   └── extract_media.ps1      # WinRT MediaTranscoder audio/video extractor & chunker
├── README.md
├── LICENSE
└── .gitignore
```

---

## Installation (Antigravity)

Clone this repository directly into your Antigravity skills directory:

```powershell
git clone https://github.com/OmarElnaggar99/vidscribe.git "$HOME\.gemini\config\skills\vidscribe"
```

Antigravity will automatically discover `vidscribe` from `SKILL.md`.

---

## Standalone Script Usage

You can also run `scripts/extract_media.ps1` directly on Windows 10/11:

### 1. Extract Audio into 12-Minute Chunks (One Pass)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\extract_media.ps1" `
  -Mode audio `
  -ChunkMinutes 12 `
  -InputPath "E:\path\to\videos" `
  -OutputDir ".\scratch\audio_chunks"
```

### 2. Extract a Short Low-FPS Visual Trim (For Noisy/Silent UI Clips)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\extract_media.ps1" `
  -Mode video `
  -Quality Vga `
  -Fps 3 `
  -StartSec 15 `
  -StopSec 75 `
  -InputPath "E:\path\to\video.m4v" `
  -OutputDir ".\scratch\video_checks"
```

---

## License

MIT License — see [LICENSE](LICENSE) for details.
