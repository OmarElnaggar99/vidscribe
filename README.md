# Vidscribe 🎬➡️📝

**Cross-agent, audio-first, quota-saving AI skill for distilling large video folders on Windows into structured study notes—without `HTTP 400 INVALID_MEDIA` errors, stream timeouts, or `ffmpeg`.**

Compatible with **[Agent Skills](https://agentskills.io)**, **Antigravity**, **Claude Code**, **OpenAI Codex CLI**, **Gemini CLI**, **Cursor**, **Windsurf**, and **OpenCode**.

[![License: MIT](https://img.shields.io/badge/License-MIT-blue.svg)](LICENSE)
[![Agent Skills](https://img.shields.io/badge/Standard-Agent%20Skills-purple.svg)](https://agentskills.io)
[![Platform: Windows 10/11](https://img.shields.io/badge/Platform-Windows%2010%2F11-0078D6.svg)]()
[![Zero External Deps](https://img.shields.io/badge/Dependencies-Zero%20(Built--in%20WinRT)-brightgreen.svg)]()

---

## Why Vidscribe?

Directly feeding raw `.m4v`, `.wmv`, `.mkv`, or large `.mp4` recordings to multimodal LLMs hits payload limits (`HTTP 400 INVALID_MEDIA`), causes `5m` stream idle timeouts, and burns expensive token quota on redundant video frames.

**Vidscribe** solves this with an **Audio-First + Selective Visual Fallback** pipeline:

| Feature | Raw Video Upload ❌ | Vidscribe (Audio-First) ✅ |
|---|---|---|
| **Payload Size** | 100–500 MB per video | `~0.7 MB/min` (`~8 MB` per 12-min chunk) |
| **Dependencies** | Requires `ffmpeg` / `python` | **Zero** — built-in Windows WinRT `MediaTranscoder` |
| **Long Lectures (2h+)** | Fails with `INVALID_MEDIA` / timeout | Auto-splits in 1 pass (`-ChunkMinutes 12`) |
| **Silent / UI Demos** | Wastes tokens on every frame | Selective `3 fps` VGA trims only for flagged timestamps |
| **Token Cost** | Very high | Up to **90%+ quota savings** |

---

## Universal Installation (All AI Agents)

Vidscribe follows the open **[Agent Skills (`SKILL.md`)](https://agentskills.io)** specification, so it works out of the box across all major AI coding agents:

### Option 1: Universal Skills CLI (`npx skills`)
```powershell
npx skills add OmarElnaggar99/vidscribe
```

### Option 2: Direct `git clone` per Agent
- **Antigravity:**
  ```powershell
  git clone https://github.com/OmarElnaggar99/vidscribe.git "$HOME\.gemini\config\skills\vidscribe"
  ```
- **Claude Code:**
  ```powershell
  git clone https://github.com/OmarElnaggar99/vidscribe.git "$HOME\.claude\skills\vidscribe"
  ```
- **OpenAI Codex CLI:**
  ```powershell
  git clone https://github.com/OmarElnaggar99/vidscribe.git "$HOME\.codex\skills\vidscribe"
  ```
- **Gemini CLI:**
  ```powershell
  git clone https://github.com/OmarElnaggar99/vidscribe.git "$HOME\.gemini\skills\vidscribe"
  ```
- **Project-local (Cursor / Windsurf / Copilot / Shared Repos):**
  ```powershell
  git clone https://github.com/OmarElnaggar99/vidscribe.git ".agents\skills\vidscribe"
  ```

---

## How the Pipeline Works

1. **One-Pass Audio Extraction & Chunking (`extract_media.ps1 -Mode audio -ChunkMinutes 12`):**
   - Uses Windows 10/11 built-in `Windows.Media.Transcoding.MediaTranscoder` (`PowerShell 5.1`) to extract `.m4a` chunks (`10–12 min`, `~7–8.5 MB`) directly from source `.mp4`/`.m4v`/`.wmv`/`.mkv` files.
   - Avoids seeking inside `.m4a` (which corrupts AAC headers) and avoids tiny 5-min chunks (which double system-prompt token overhead).
2. **Bounded Worker Analysis:**
   - Processes **1 audio chunk per worker/subagent** using a fast multimodal model (`Flash` / lightweight model) to extract structured study notes, ASCII filename suffixes, and exact `[MM:SS-MM:SS]` visual-check flags.
3. **Selective Visual Fallback (`-Mode video -Quality Vga -Fps 3`):**
   - Only for noisy, silent, or UI-heavy timestamps, trims short `30–90s` low-FPS `VGA` `.mp4` clips so the AI can read small software menus, tables, or lab hardware.
4. **Structured Output & Cleanup:**
   - Writes `00_<Topic>_Study_Notes.md`, renames raw videos descriptively (keeping chronological prefixes + CSV rename log), updates your study index, and deletes all temporary scratch files.

---

## Standalone Script Usage

Run `scripts/extract_media.ps1` directly on Windows 10/11 without any AI agent:

### Extract Audio into 12-Minute Chunks (One Pass)
```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File ".\scripts\extract_media.ps1" `
  -Mode audio `
  -ChunkMinutes 12 `
  -InputPath "E:\path\to\videos" `
  -OutputDir ".\scratch\audio_chunks"
```

### Extract a Short Low-FPS Visual Trim (For Silent/UI Clips)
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

## Repository Structure

```text
vidscribe/
├── SKILL.md                   # Cross-agent skill specification (agentskills.io)
├── scripts/
│   └── extract_media.ps1      # Zero-dependency WinRT MediaTranscoder extractor
├── README.md
├── LICENSE
└── .gitignore
```

---

## Keywords & Use Cases

`agent-skills` · `claude-code` · `codex-cli` · `gemini-cli` · `cursor-skills` · `antigravity` · `video-to-notes` · `lecture-summarizer` · `audio-first` · `windows-powershell` · `winrt` · `mediatranscoder` · `no-ffmpeg` · `token-optimization` · `multimodal-ai` · `study-notes`

---

## License

MIT License — see [LICENSE](LICENSE) for details.
