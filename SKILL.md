---
name: vidscribe
description: >-
  Audio-first, quota-saving workflow for distilling large video folders on Windows
  into structured study notes without HTTP 400 INVALID_MEDIA errors, stream timeouts,
  or wasted Pro/Flash quota. Extracts 10-12 min .m4a chunks directly from source
  videos via WinRT MediaTranscoder, runs bounded Flash workflows (1 chunk/agent),
  uses short VGA trims only for silent/ambiguous screens, and cleans up scratch media.
---

# Vidscribe

## Overview

Directly calling `read_file` on `.m4v`, `.wmv`, or large `.mp4` files in the main
agent causes `HTTP 400 INVALID_MEDIA` errors and bloats Pro token usage.
This skill extracts `10–12 minute` (`~7–8.5 MB`) `.m4a` chunks **directly from the source videos** in one pass, analyzes them in `Flash` with strict per-turn payload discipline, and reserves compressed `Trim` video clips strictly for moments where on-screen UI, tables, or physical hardware cannot be understood from audio alone.

## Dependencies

- **OS:** Windows 10/11 with PowerShell 5.1 (uses built-in `Windows.Media.Transcoding.MediaTranscoder` + `Shell.Application`; does **not** require `ffmpeg`, `python`, or `uv`).
- **Execution:** `run_workflow` (`model="flash"`, `asyncio.Semaphore(4)`) for large batches, or `invoke_subagent` (`TypeName: "self"`, `Model: "flash"`) for small folders (≤ 5 short clips).

## Quick Start

Extract lightweight `.m4a` audio directly into `≤ 12-minute` (`~8.5 MB`) chunks in one pass:

```powershell
powershell -NoProfile -ExecutionPolicy Bypass -File "$HOME\.gemini\config\skills\vidscribe\scripts\extract_media.ps1" `
  -Mode audio `
  -ChunkMinutes 12 `
  -InputPath "E:\path\to\videos" `
  -OutputDir "<ArtifactDir>\scratch\audio_chunks"
```

## Utility Scripts

`scripts/extract_media.ps1` uses `System.IO.FileStream` + `AsRandomAccessStream()` (avoiding `StorageFile::GetFileFromPathAsync` which fails in sandboxes):

- **`-Mode audio -ChunkMinutes 12`**: Transcodes each video to `.m4a` (`AudioEncodingQuality::Low`, ~0.7 MB/min) and **auto-splits any video > 12 min directly from the source `.mp4`/`.m4v`** into `12-minute` (`~8.5 MB`) parts.
- **`-Mode video`**: Transcodes a single file or folder to low-bitrate, low-FPS `.mp4`:
  - `-Quality Qvga` (default, `320x240`, smallest size) or `Vga` (`640x480`, use with short `-StartSec`/`-StopSec` trims to read small UI table headers).
  - `-StartSec <int>` / `-StopSec <int>`: Trim only the needed window (e.g. 30–90 seconds).
  - `-VideoBitrate 220000 -Fps 3`: Ideal for screen recordings and hardware demos.

## Workflow

1. **Extract audio directly into `10–12 min` (`~7–8.5 MB`) chunks from source videos.**
   - Always pass `-ChunkMinutes 12` (or `10`) on the source video folder. For huge folders (>2 hours of video), split the file list across 2–3 parallel PowerShell jobs.
   - **NEVER trim an already-extracted `.m4a` with `-StartSec > 0`** — `MediaTranscoder` produces malformed AAC headers when seeking inside `.m4a`, causing `INVALID_ARGUMENT (400)` API errors.
   - **Never skip "silent" filenames without checking:** Always test a 1-chunk audio sample (`part01`) first (some "silent" recordings actually contain full narration).
2. **Choose the right chunk size for quota & speed.**
   - **Sweet spot:** `10–12 minutes` (`~7–8.5 MB`) per chunk.
   - Avoid tiny `5-min` chunks on long courses: every `agent()` call pays ~27k system-prompt input tokens, so `5-min` chunks double API calls, runtime, and `HTTP 429` quota burn.
   - Avoid `> 10 MB` chunks or multi-chunk accumulation in one subagent: re-uploading accumulated media across turns hits the `5-min stream idle timeout` or `wsasend` drops.
3. **Analyze audio with `Flash` (`1` chunk per `agent()` call in `run_workflow`).**
   - For >5 chunks, use `run_workflow` with `asyncio.Semaphore(4)`, `model="flash"`, and **1 chunk per `agent()` call**, saving results incrementally to `chunk_results.json`.
   - For ≤5 short chunks (<8 MB total), a single `Flash` subagent (`read_file` 1 file per turn) is fine.
   - Aggregate per-video study notes in the main agent or a single Python/JSON pass—**do not** spawn extra `agent()` calls just to summarize JSON.
4. **Selective visual fallback (only for flagged clips).**
   - For truly silent clips or specific timestamps needing screen/table clarity, run `extract_media.ps1 -Mode video` with `-StartSec`/`-StopSec` (`Vga` at `3 fps` for tiny table text, or `Qvga` for general layout).
   - Send those `.mp4` clips to `Flash` (`1` `.mp4` per turn).
5. **Write study notes, rename descriptively, update index, and clean up.**
   - Write a structured `00_<Topic>_Study_Notes.md` in the target folder.
   - Rename original videos descriptively while preserving chronological prefixes (`01_[YYYY-MM-DD_HHMM]_...`) and logging to CSV.
   - Update `00_Start_Here_Study_Index.md` if present.
   - Delete temporary scratch `.m4a`/`.mp4` directories immediately after finishing.

## Common Mistakes

- **Trimming `.m4a` files with `-StartSec > 0`:** Produces corrupted AAC headers (`INVALID_ARGUMENT 400`). Always trim from the original video.
- **Extracting full 1-hour `.m4a` files first and splitting later:** Wastes 2× transcoding time; use `-ChunkMinutes 12` in one pass.
- **Using 5-minute chunks on 10+ hour folders:** Doubles token overhead (~27k/call) and triggers `HTTP 429` quota exhaustion.
- **Accumulating multiple 7–9 MB `.m4a` files in one subagent:** Triggers `5m0s stream idle timeout` on later turns due to re-upload size.
