# design_doc_v2.md  
## Phase 1 Design Document — CLI‑First Navidrome Playlist Repair

---

## 1. Document Purpose and Scope

This document defines **requirements, behavior, constraints, and architecture** for Phase 1 of a CLI‑first playlist repair tool for Navidrome.

This document is intended for **automated development using Codex**.

This document **does not define development steps**.  
All development steps must be defined in separate files named `docs/dev_plan<N>.md`.

---

## 2. Encoding and Formatting Requirements

- File encoding: UTF‑8 (no BOM)
- Line endings: LF
- Punctuation: ASCII only
- No smart quotes, em dashes, arrows, or special symbols

---

## 3. Project Structure

Project root:

- Linux: `/home/<user>/dev/playlist_mgr_core`
- Windows (editing only): `C:\dev\playlist_mgr_core`

Directory layout:

- `plmgr.py` — root CLI entrypoint
- `bin/` — CLI command implementations
- `ndpm_core/` — pure library code
- `tests/` — unit tests
- `examples/` — test fixtures
- `scripts/` — setup scripts
- `docs/` — design documents and dev plans

---

## 4. Execution Model

### Root Entrypoint

- `plmgr.py` is the only executable entrypoint.
- It dispatches to command handlers in `bin/`.

### Command Layer (`bin/`)

Responsibilities:

- argument parsing
- user interaction
- output formatting

Restrictions:

- no business logic
- no filesystem mutation except via core library calls

### Core Library (`ndpm_core/`)

Responsibilities:

- playlist parsing
- matching logic
- atomic write and backup logic
- Navidrome API interaction

Restrictions:

- no CLI code
- no printing
- no user interaction

---

## 5. Playlist I/O Semantics

### Reading Playlists

- Encoding: UTF‑8
- Strip UTF‑8 BOM if present
- Normalize Unicode to NFC
- Accept LF or CRLF
- Ignore:
  - empty lines
  - comment lines starting with `#`
- Return value:
  - list of **relative paths**
  - path separators normalized to `/`

### Writing Playlists

- Encoding: UTF‑8
- Line endings: LF (`\n`) regardless of platform
- Always normalize on write
- Write only track paths
- Do not write comments

---

## 6. Matching Engine

### Candidate Scan Scope

- Default scan directory: playlist file parent directory
- File types: `.mp3`
- Non‑recursive
- Case‑insensitive filename comparison
- Future extension: configurable music root with recursive scan

### Scoring Algorithm

- Use Python standard library only
- Implementation: `difflib.SequenceMatcher`
- Score definition:
  - float in range `[0.0, 1.0]`
  - higher is better
  - `1.0` indicates exact match
- If no candidate exceeds minimum similarity threshold:
  - return `None`

### Tie‑Breaking Rules

1. Highest score
2. Shortest filename
3. Lexicographic order

---

## 7. Atomic Write and Backup Semantics

### Backup Behavior

- Before modifying a playlist:
  - create `playlist.m3u.bak_YYYYMMDD_HHMMSS`
- Backup must exist before any write attempt

### Atomic Write Procedure

1. Write new content to temp file in same directory
2. Flush and fsync temp file
3. Replace original using `os.replace()`

Platform notes:

- Linux: atomic on same filesystem
- Windows NTFS: `os.replace()` is atomic

Failure behavior:

- If replace fails:
  - original file remains unchanged
  - temp file is removed

---

## 8. CLI Command Behavior

### analyze

- Input: playlist path
- Behavior:
  - load playlist
  - identify missing tracks
  - compute best matches
- Output:
  - human‑readable report by default
  - JSON when `--json` is specified

### repair

Modes:

- `--dry-run`
- `--auto`
- `--interactive`

Behavior:

- propose replacements using matching engine
- create backup before writing
- write only when not in dry‑run mode

### sync

- Upload repaired playlist to Navidrome
- Authentication via config file

---

## 9. JSON Output Schema

Used by `analyze` and `repair --dry-run` when `--json` is specified.

```
{
  "playlist": "string",
  "missing": [
    {
      "original": "string",
      "candidates": [
        {
          "path": "string",
          "score": number
        }
      ]
    }
  ]
}
```

Rules:

- `candidates` sorted by descending score
- Maximum candidates per missing item: 3

---

## 10. Navidrome Sync

### Authentication

- Config file: `~/.ndpm/config.json`
- Supports:
  - username/password
  - API token

### Failure Behavior

- Core returns structured error
- CLI prints human‑readable message
- No partial uploads

---

## 11. Testing Requirements

- All tests are unit tests
- Location: `tests/`
- Naming: `test_<module>.py`
- Fixtures:
  - stored in `examples/`
  - referenced explicitly in tests

Test execution:

- Linux/macOS:
  - `.venv/bin/python -m unittest -v`
- Windows:
  - `python.exe -m unittest -v`

---

## 12. Guardrails

- No new dependencies without explicit approval in a dev plan
- Standard library only by default
- Each dev plan implements exactly one atomic change
- Tests must pass before commit
- Commits must follow conventional commit format

---

## 13. Terminology

**Not in code/tests**  
Means:  
Do not implement, reference, or stub this item until the dev plan step that explicitly introduces it.

---

## 14. Phase 1 Completion Criteria

Phase 1 is complete when:

- `analyze` produces correct reports and JSON
- `repair --dry-run` produces proposals without writing
- `repair --auto` writes repaired playlists with backups
- atomic writes and logging are verified
- all unit tests pass locally and in CI

