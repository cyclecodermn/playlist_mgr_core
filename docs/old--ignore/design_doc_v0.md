# Phase 1 Design Document — CLI‑first Navidrome Playlist Repair  
*(Codex + VS Code workflow)*

---

## 1. Goal and Overview

Build a **CLI‑first** playlist repair engine for Navidrome that is explicitly designed to become the backend for a future web UI.

The Phase 1 deliverable is a robust, testable Python package and CLI that:

- analyzes `.m3u` playlists against real `.mp3` files  
- suggests and applies repairs using fuzzy matching  
- creates timestamped backups and performs atomic writes  
- logs actions with rotation  
- exposes a stable library API that can be wrapped by a future FastAPI service  

This document is tailored for iterative development with **Codex inside VS Code**. Development proceeds in a tight loop:

1. Create a short `dev_plan` file  
2. Complete exactly one task from that plan  

The document explains where code lives, what to reuse from the GUI repo, and how to structure incremental work so Codex can generate code, tests, and commits reliably.

---

## 2. Project Layout, Locations, and Environment

### Primary working repo (Phase 1)

`/dev/playlist_mgr_core`

### Keep original GUI repo for reference

`~/Navidrome_Playlist_Manager`

### Recommended directory structure

`/dev/playlist_mgr_core`  
- `ndpm_core/` — core library (playlist I/O, matching, Navidrome API)  
- `cli/` — CLI entrypoints (`ndpm`)  
- `tests/` — unittest test cases and fixtures  
- `examples/` — sample playlists and mp3 filename fixtures  
- `scripts/` — setup and helper scripts  
- `docs/` — development plans  
- `requirements.txt`  
- `README.md`

### Environment

- Use a Python `venv` for development  
- Provide `scripts/setup_dev.sh` to create and activate the venv and install requirements  
- Development Python: system Python 3.12+ inside venv  
- Logging path (dev): `/dev/playlist_mgr_core/logs/ndpm.log`  
- Logging path (future prod): `/var/log/ndpm/ndpm.log`

---

## 3. Reuse Strategy from Navidrome Playlist Manager

### Reuse directly (copy into `ndpm_core/` with minimal edits)

- `navidrome_api.py`  
  HTTP calls, auth flow, endpoints → `ndpm_core/navidrome_api.py`

- Playlist I/O helpers  
  Reading and writing `.m3u` files → `ndpm_core/playlist_io.py`

- Matching helpers and scoring functions  
  Pure algorithmic code → `ndpm_core/matching.py`

### Use as guidance (refactor into library functions)

- High‑level repair flow in `gui_app.py`  
  Extract algorithmic steps (backup → compute suggestions → apply replacements) and re‑implement as pure functions with clear inputs and outputs

- Heuristics  
  Confidence thresholds and multi‑stage matching become defaults in `matching.py`, exposed via CLI flags

### Ignore entirely

- Tkinter UI code and event loop  
- Windows `.bat` scripts  
- GUI‑only logging or formatting

### Codex guidance

- Preserve function names where sensible to ease future integration  
- Add unit tests for every extracted function before using it in CLI commands  

---

## 4. Phase 1 Scope, CLI Commands, and Behavior

### Minimum viable features

1. `ndpm analyze <playlist>`  
   Prints a JSON summary and human‑readable report of missing entries and best matches (dry‑run)

2. `ndpm repair <playlist> --auto --threshold N`  
   Auto‑apply matches with score ≤ threshold; create backup before write

3. `ndpm repair <playlist> --interactive`  
   Terminal step‑through accept/reject per track

4. `ndpm sync --playlist <playlist> --navidrome-url <url>`  
   Optional upload of repaired playlist via Navidrome API

5. Atomic writes and timestamped backups  
6. Logging with daily rotation (keep 5 days)  
7. Unit tests for parsing, matching, backup, and atomic write behavior  

### CLI UX details

- `--dry-run` and `--json` flags for machine consumption  
- `--yes` flag to skip interactive confirmations  
- Interactive mode prints numbered suggestions and accepts `y / n / a`  
- All writes create `playlist.m3u.bak_YYYYMMDD_HHMMSS` before modification  

### Data handling rules

- Normalize Unicode (NFC)  
- Strip BOM  
- Handle CRLF  
- Candidate pool is the set of `.mp3` files in the playlist directory  
- Matching returns best candidate and numeric score (lower is better)  

---

## 5. Codex + VS Code Development Workflow

This section mirrors your established Codex workflow exactly.

### Where to store dev plans

All dev plans live in:

`docs/dev_plan1.md`, `docs/dev_plan2.md`, …

Each plan preserves the same structure and guardrails.

### Two‑step iterative loop

1. **Create a new dev plan**

   Use your standard Codex prompt, targeting the next numbered dev plan file.

2. **Complete one task from the dev plan**

   Ask Codex for the next best step, then implement exactly one atomic change:
   - code  
   - tests  
   - commit  

### VS Code workflow

- Open `/dev/playlist_mgr_core` in VS Code  
- Activate the venv  
- Use Codex to generate dev plans and implement steps  
- Run tests locally before committing  

### Dev plan expectations

Each dev plan must include:

- Numbered steps with checkpoints  
- Explicit “not in code/tests” notes  
- A test description per checkpoint  
- An unchanged Rules/Guardrails block  

Codex output must be **only** the dev plan text.

---

## 6. Roadmap, Milestones, Deliverables, and Guardrails

### Roadmap

**Basic (weeks 0–2)**  
- Repo skeleton and venv setup  
- Extract API, playlist I/O, and matching logic  
- Implement `ndpm analyze` and `ndpm repair --dry-run`

**Intermediate (weeks 2–5)**  
- Interactive and auto repair modes  
- Navidrome sync with mocked tests  
- CI for unit tests

**Advanced (weeks 5+)**  
- Harden matching heuristics  
- Refactor core into stable library  
- Add FastAPI wrapper and minimal web UI (Phase 2)

### Deliverables (Phase 1)

- `ndpm` CLI with analyze and repair commands  
- `ndpm_core` library  
- Unit test coverage for core behaviors  
- `scripts/setup_dev.sh`  
- Multiple dev plans created and executed  
- README with usage and development notes  

### Acceptance criteria

- `ndpm analyze` reports missing tracks and matches  
- `ndpm repair --auto` writes repaired playlists with backups  
- Tests pass locally and in CI  
- Logs show atomic writes and backups  
- Commits are clean and narratable  

### Guardrails

- Always run tests using the venv interpreter  
- Change only what the current dev step requires  
- No new dependencies unless explicitly approved  
- No JavaScript or UI redesign in Phase 1  
- If unsure, stop at the checkpoint and ask  

---

## 7. Final Notes for Codex Usage

- Feed Codex one atomic task at a time  
- Keep dev plans short and incremental  
- Preserve dev plan structure exactly  
- Treat the original GUI repo as a reference library, not a dependency  

