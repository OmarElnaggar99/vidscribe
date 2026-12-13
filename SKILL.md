---
name: vidscribe
description: >-
  Cross-agent, audio-first, quota-saving workflow for distilling large video
  folders on Windows into structured study notes without HTTP 400 INVALID_MEDIA
  errors, stream timeouts, or wasted LLM token quota. Works with Antigravity,
  Claude Code, Codex CLI, Gemini CLI, Cursor, and any Agent Skills-compatible
  AI assistant. Extracts 10-12 min .m4a chunks directly from source videos via
  built-in Windows WinRT MediaTranscoder (zero ffmpeg/python required), runs
  bounded subagent/worker passes (1 chunk per worker), uses short VGA 3fps trims
  only for silent or visually ambiguous screens, and cleans up scratch media.
---

# Vidscribe

## Overview

Directly feeding raw `.m4v`, `.wmv`, or large `.mp4` files to multimodal AI agents causes `HTTP 400 INVALID_MEDIA` / payload-limit errors, 5-minute stream timeouts, and massive token/quota waste on redundant video frames.

**Vidscribe** flips the workflow to **Audio-First + Selective Visual Fallback**:
1. Extract `10–12 minute` (`~7–8.5 MB`) `.m4a` chunks **directly from the source videos** in one pass using built-in Windows WinRT APIs.
2. Analyze audio chunks in lightweight/fast workers (e.g., `Flash` / fast subagents) with **1 chunk per worker/turn** so payloads stay under `10 MB`.
3. Reserve compressed low-FPS `VGA` `.mp4` trims strictly for moments where on-screen UI, tables, or physical hardware cannot be understood from audio alone.

## Dependencies

- **OS:** Windows 10/11 with PowerShell 5.1 (uses built-in `Windows.Media.Transcoding.MediaTranscoder` + `Shell.Application`; requires **zero** third-party tools—no `ffmpeg`, `python`, or `uv`).
- **AI Agent:** Any multimodal AI coding agent supporting the [Agent Skills](https://agentskills.io) standard (Antigravity, Claude Code, Codex CLI, Gemini CLI, Cursor, Windsurf, etc.).
  - **Antigravity:** Use `run_workflow` (`model="flash"`, `asyncio.Semaphore(4)`) for large batches, or `invoke_subagent` (`TypeName: "self"`, `Model: "flash"`) for small folders (≤ 5 short clips), and `read_file` for media inspection.
  - **Claude Code / Codex / Gemini CLI / Cursor / Others:** Use your agent's subagent/parallel task runner with a fast/lightweight multimodal model and pass `1` `.m4a` or `.mp4` chunk per worker turn.

## Quick Start

Locate `scripts/extract_media.ps1` inside this skill's directory (e.g., `~/.gemini/config/skills/vidscribe/`, `~/.claude/skills/vidscribe/`, `~/.codex/skills/vidscribe/`, or `.agents/skills/vidscribe/`) and run:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "<skill-dir>\scripts\extract_media.ps1" `
  -Mode audio `
  -ChunkMinutes 12 `
  -InputPath "E:\path\to\videos" `
  -OutputDir ".\scratch\audio_chunks"
```

## Utility Script (`scripts/extract_media.ps1`)

Uses `System.IO.FileStream` + `AsRandomAccessStream()` (avoiding `StorageFile::GetFileFromPathAsync` which fails in restricted sandboxes):

- **`-Mode audio -ChunkMinutes 12`**: Transcodes each video to `.m4a` (`AudioEncodingQuality::Low`, `~0.7 MB/min`) and **auto-splits any video > 12 min directly from the source `.mp4`/`.m4v`** into `12-minute` (`~8.5 MB`) parts.
- **`-Mode video`**: Transcodes a single file or folder to low-bitrate, low-FPS `.mp4`:
  - `-Quality Qvga` (default, `320x240`, smallest size) or `Vga` (`640x480`, use with short `-StartSec`/`-StopSec` trims to read small UI table headers).
  - `-StartSec <int>` / `-StopSec <int>`: Trim only the needed window (e.g., `30–90` seconds).
  - `-VideoBitrate 220000 -Fps 3`: Ideal for screen recordings and hardware demos.

## Workflow

1. **Extract audio directly into `10–12 min` (`~7–8.5 MB`) chunks from source videos.**
   - Always pass `-ChunkMinutes 12` (or `10`) on the source video folder. For huge folders (>2 hours of video), split the file list across 2–3 parallel PowerShell jobs.
   - **NEVER trim an already-extracted `.m4a` with `-StartSec > 0`** — `MediaTranscoder` produces malformed AAC headers when seeking inside `.m4a`, causing `INVALID_ARGUMENT (400)` API errors.
   - **Never skip "silent" filenames without checking:** Always test a 1-chunk audio sample (`part01`) first (some "silent" recordings actually contain full narration).
2. **Choose the right chunk size for quota & speed.**
   - **Sweet spot:** `10–12 minutes` (`~7–8.5 MB`) per chunk.
   - Avoid tiny `5-min` chunks on long courses: every worker call pays full system-prompt input tokens, so `5-min` chunks double API calls, runtime, and `HTTP 429` quota burn.
   - Avoid `> 10 MB` chunks or multi-chunk accumulation in one worker: re-uploading accumulated media across turns hits `5-min stream idle timeout` or `wsasend` drops.
3. **Analyze audio in bounded fast-model workers (`1` chunk per worker).**
   - Process **1 chunk per worker call** (or per turn, never accumulating multiple 8 MB chunks in one context).
   - For each video/chunk, extract:
     - A concise ASCII filename suffix (max 50 chars, underscores).
     - Structured study notes (key parameters, commands, workflows, warnings/troubleshooting).
     - `Needs_Video_Check: true/false` with exact timestamps `[MM:SS-MM:SS]` **only** if silent, noisy, or referencing unreadable on-screen UI/hardware.
   - Aggregate per-video study notes in the main agent or a single script pass—**do not** spawn extra LLM calls just to merge JSON.
4. **Selective visual fallback (only for flagged clips).**
   - For truly silent clips or specific timestamps needing screen/table clarity, run `extract_media.ps1 -Mode video` with `-StartSec`/`-StopSec` (`Vga` at `3 fps` for tiny table text, or `Qvga` for general layout).
   - Inspect those `.mp4` clips (`1` `.mp4` per turn).
5. **Write study notes, rename descriptively, update index, and clean up.**
   - Write a structured `00_<Topic>_Study_Notes.md` in the target folder.
   - Rename original videos descriptively while preserving chronological prefixes (`01_[YYYY-MM-DD_HHMM]_...`) and logging to CSV.
   - Update any study index (e.g., `00_Start_Here_Study_Index.md`) if present.
   - Delete temporary scratch `.m4a`/`.mp4` directories immediately after finishing.

## Common Mistakes

- **Trimming `.m4a` files with `-StartSec > 0`:** Produces corrupted AAC headers (`INVALID_ARGUMENT 400`). Always trim from the original video.
- **Extracting full 1-hour `.m4a` files first and splitting later:** Wastes 2× transcoding time; use `-ChunkMinutes 12` in one pass.
- **Using 5-minute chunks on 10+ hour folders:** Doubles token overhead and triggers `HTTP 429` quota exhaustion.
- **Accumulating multiple 7–9 MB `.m4a` files in one subagent:** Triggers `5m0s stream idle timeout` on later turns due to re-upload size.
