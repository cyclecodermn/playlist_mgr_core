# design_doc6.md  
## Phase 1 Design Document - CLI-First Navidrome Playlist Repair

---

## 1. Document purpose and scope

This document defines requirements, behavior, constraints, and architecture for Phase 1 of a CLI-first playlist repair tool for Navidrome.  
It is written for automated development with Codex running in an Ubuntu + VS Code environment.

This document does not contain development steps. All dev steps must be authored separately as `docs/dev_plan<N>.md`.

---

## 2. Encoding and formatting requirements

- File encoding: UTF-8 (no BOM).  
- Line endings: LF.  
- Punctuation: ASCII only.  
- Do not use smart quotes, em dashes, arrows, or non-ASCII symbols.

---

## 3. Project layout

Project root (Ubuntu):

```
/home/<user>/dev/playlist_mgr_core
```

Directory layout:

- `plmgr.py` - root CLI entrypoint  
- `bin/` - CLI command implementations (argument parsing, UX)  
- `ndpm_core/` - pure library code (playlist I/O, matching, atomic write, Navidrome API)  
- `tests/` - unit tests (unittest)  
- `examples/` - test fixtures (sample playlists and mp3 files)  
- `scripts/` - setup and helper scripts  
- `docs/` - design documents and dev plans

---

## 4. Execution model and separation of concerns

### Root entrypoint

- `plmgr.py` is the single executable entrypoint used during development and testing.
- It delegates to command handlers implemented in `bin/`.

### Command layer (`bin/`)

- Responsibilities: argument parsing, user interaction, output formatting.
- Must not implement business logic or perform low-level file operations directly; it must call `ndpm_core` functions.

### Core library (`ndpm_core/`)

- Responsibilities: playlist parsing, matching logic, atomic write and backup logic, Navidrome API interaction.
- Must contain pure, unit-testable functions.
- Must not perform CLI printing or prompt for user input.

---

## 5. Playlist I/O semantics

### General

- All playlist I/O operates under UTF-8 encoding.
- Strip UTF-8 BOM if present.
- Normalize Unicode to NFC on read and write.
- Accept both LF and CRLF on read; always write LF (`\n`).

### Reading playlists

- Input: path to `.m3u` file.
- Parse rules:
  - Preserve EXTINF metadata lines and associate them with the following track path. This choice is intentional; tests must include EXTINF round-trip cases.
  - Treat lines starting with `#` that are not EXTINF as comments; preserve them in memory but they are not required to be written back unless explicitly preserved by caller.
  - Ignore empty lines.
- Path handling:
  - Return a list of entries where each entry is a dict:
    ```
    {
      "index": integer,            # zero-based index in playlist file order
      "raw_path": "string",        # path string as found in file
      "path_type": "relative" | "absolute",
      "relative_path": "string|null",   # relative to playlist parent directory if convertible
      "absolute_path": "string",        # absolute, normalized path resolved against playlist parent when possible
      "extinf": "string|null"      # associated EXTINF line if present
    }
    ```
  - `relative_path` is set when `raw_path` is relative or when an absolute path is inside the playlist parent directory; otherwise `relative_path` is `null`.
  - `absolute_path` is formed by joining `relative_path` with the playlist parent directory when available; if only an absolute `raw_path` exists, normalize and use it as `absolute_path`.
  - `absolute_path` is normalized using `os.path.realpath(os.path.normpath(<path>))` to make behavior deterministic across environments.
  - Path separators in `relative_path` must use `/`.
  - Policy alignment with writing: writes must prefer `relative_path` when present; absolute paths outside the playlist directory are rejected unless `preserve_absolute=True` or `convert_to_relative` is provided.

### Writing playlists

- Encoding: UTF-8.
- Line endings: LF (`\n`) on all platforms.
- Write behavior:
  - By default, write track paths as relative paths (relative to the playlist parent directory).
  - If an entry has an absolute path outside the playlist parent directory:
    - Default behavior: reject write for that entry by raising `NDPMWritePolicyError` (a `ValueError`-derived exception) from the core library. The CLI surfaces this as a user-friendly message and a non-zero exit code.
    - Optional behaviors controlled by API parameters:
      - `preserve_absolute=True` to write the original `raw_path` unchanged.
      - `convert_to_relative=<path>` to rewrite using a provided music root when possible.
  - EXTINF/comment preservation controls (API parameters with defaults):
    - `preserve_extinf=True` (default).
    - `preserve_comments=False` (default) - unrelated comment lines are omitted unless explicitly requested.

---

## 6. Matching engine

### Candidate discovery

- Default candidate directory: the playlist file parent directory.
- File types: files with extension `.mp3` (case-insensitive match of extension).
- Discovery mode: non-recursive by default.
- Discovery is configurable via CLI flags or config to use a different directory and to enable recursive scanning.
- Performance note: recursive discovery can be expensive on large libraries; the CLI should allow limiting maximum depth (for example, `--max-depth`) or using a configured music root to narrow the scan.
- Discovery lists filenames as returned by the filesystem; scoring compares lowercased names. Tests must run on a case-sensitive filesystem (Ubuntu).

### Normalization for matching

- For scoring, compare filenames after:
  - Unicode NFC normalization.
  - Stripping file extensions for name comparison (extension preserved for candidate path).
  - Lowercasing for comparison only (matching is case-insensitive for scoring).
  - Optional (off by default): strip common leading track numbers/prefixes like `01 - ` or `1_` when `--normalize-names` is provided or enabled via config.

### Scoring algorithm

- Use Python standard library only: `difflib.SequenceMatcher` ratio.
- Score definition:
  - float in range `[0.0, 1.0]`.
  - higher is better.
  - `1.0` indicates exact match.
- Default minimum similarity threshold: `0.80` (configurable via CLI `--threshold`).
- If no candidate has score >= threshold, return `None` for that missing entry.

### Tie-breaking

- When multiple candidates share the same score:
  1. Prefer the candidate with the shortest basename (filename without directory).
  2. Then prefer lexicographically smaller relative path (stable ordering).
  3. If still tied, preserve discovery order for determinism.

---

## 7. Atomic write and backup semantics

### Backup behavior

- Before modifying a playlist:
  - create `playlist.m3u.bak_YYYYMMDD_HHMMSSZ` in the same directory as the playlist, using a UTC timestamp.
- Example: `playlist.m3u.bak_20260117_134501Z`.
- Collision handling: if a backup with the same timestamp exists, append `_1`, `_2`, etc.
- Backup must exist before any write attempt.

### Atomic write procedure

1. Write new content to a temp file in the same directory.
2. Flush and fsync the temp file.
3. Replace the original using `os.replace()`.
4. POSIX systems: fsync the containing directory entry to ensure durability (best-effort on platforms that support it).

Platform notes and fallback:

- Linux ext4/xfs: `os.replace()` is atomic on the same filesystem.
- Network or virtual filesystems (e.g., SMB/NFS) may not guarantee atomicity.
- Deterministic fallback when atomic replace cannot be guaranteed:
  1. Write temp file and fsync.
  2. Compute SHA-256 checksum of temp file.
  3. Copy temp file contents over the original path.
  4. Recompute SHA-256 of the destination and verify it matches the temp file checksum.
  5. If verification fails, restore from backup and report an error.
  6. Remove temp file.
- Tests must run on local filesystems; do not run atomic-write tests on network filesystems.

Failure behavior:

- If replace or fallback copy fails:
  - the original file remains unchanged or is restored from backup.
  - the temp file is removed if possible.
  - the backup remains for manual recovery.

---

## 8. CLI command behavior

### Common flags

- `--json` : output machine-readable JSON.
- `--dry-run` : do not write files; only propose changes.
- `--threshold <float>` : similarity threshold in `[0.0,1.0]`; default `0.80`.
- `--recursive` : enable recursive candidate discovery (optional).
- `--yes` : accept all automatic decisions without prompting in interactive flows.

### analyze

- Input: playlist path.
- Behavior:
  - Load playlist entries.
  - Discover candidate `.mp3` files per discovery rules.
  - For each missing entry (see definition below), compute up to 3 best candidates with scores.
- Output:
  - Human report by default.
  - JSON when `--json` is specified (see JSON schema).

Missing entry definition:

- An entry is considered missing when the `absolute_path` derived from the playlist and `raw_path` does not exist on disk after normalization (NFC) and path resolution against the playlist parent directory.

### repair

- Modes:
  - `--dry-run` : propose replacements only.
  - `--auto` : apply replacements automatically when `score >= threshold`.
  - `--interactive` : prompt per missing entry.
- Canonical rule: `--auto` applies replacements when `score >= threshold`.
- Interactive UX:
  - For each missing entry, display index, original path, and up to 3 candidates with scores.
  - Prompt options:
    - `y` : apply the currently selected candidate for this entry.
    - `n` : skip this entry.
    - `a` : apply the currently selected candidate for this entry and apply the same decision automatically for remaining entries where the candidate basename (case-insensitive, extension ignored) matches and `score >= threshold`.
    - `s` : show the next candidate for this entry.
    - `q` : abort repair (no writes).
  - `--yes` may be combined with `--auto` to accept all eligible replacements without prompting.

### sync

- Upload repaired playlist to Navidrome via API.
- Authentication via config file (see section 10).
- On failure, return structured error and do not modify local files.

---

## 9. JSON output schema

Used by `analyze` and `repair --dry-run` when `--json` is specified.

```
{
  "playlist": "string",            # absolute path to playlist file
  "entries": [
    {
      "index": integer,           # zero-based index in playlist
      "original": "string",       # raw_path as found in file
      "relative_path": "string|null", # relative to playlist parent or null
      "missing": boolean,
      "candidates": [
        {
          "path": "string",       # candidate path relative to playlist parent when possible; otherwise absolute
          "score": number          # float
        }
      ]
    }
  ]
}
```

Rules:

- `candidates` sorted by descending score.
- `candidates` list length <= 3.
- For entries where `missing` is `false`, `candidates` must be an empty array (`[]`).
- All `path` fields are relative to the playlist parent directory when possible; otherwise they are absolute. Consumers must join relative paths with the playlist parent directory (for example, `os.path.join(playlist_parent, path)`).
- `score` values are floats serialized with full precision; tests should assert within a tolerance (for example, absolute difference <= 1e-6).

Example (single missing entry):

```
{
  "playlist": "/home/user/dev/playlist_mgr_core/examples/sample.m3u",
  "entries": [
    {
      "index": 3,
      "original": "Artist/Album/Missing Track.mp3",
      "relative_path": "Artist/Album/Missing Track.mp3",
      "missing": true,
      "candidates": [
        { "path": "Artist/Album/Missing Track (Remastered).mp3", "score": 0.92 },
        { "path": "Artist/Album/Missing Track - Live.mp3", "score": 0.88 }
      ]
    }
  ]
}
```

---

## 10. Navidrome sync and configuration

### Configuration file

- Location: `~/.ndpm/config.json`. Callers must expand `~` using the `HOME` environment variable or `os.path.expanduser`.
- Format:
  ```
  {
    "navidrome_url": "https://navidrome.example",
    "auth": {
      "type": "token" | "basic",
      "token": "string",          # if type == token
      "username": "string",       # if type == basic
      "password": "string"        # if type == basic
    }
  }
  ```
- CLI must validate presence of required fields before attempting sync.

### Sync behavior

- Use HTTPS to communicate with Navidrome.
- On authentication failure, return structured error and do not modify local files.
- No partial uploads: either the playlist is uploaded successfully or the operation fails.

---

## 11. Logging

- Logging location (development): `logs/ndpm.log` relative to the repository root.
- Rotation: daily rotation, retain 5 days.
- Default log level: `INFO`. Use `DEBUG` when `--verbose` is specified.
- Log entries must include UTC timestamp, module name, level, and message.
- Ensure the `logs/` directory exists before writing.
- Do not log secrets (passwords, tokens).
- Path override precedence: if environment variable `NDPM_LOG_PATH` is set to a non-empty value, it overrides the default `logs/ndpm.log`. Otherwise, the default path is used.

---

## 12. Testing requirements and fixtures

- All tests are unit tests using Python `unittest`.
- Tests located under `tests/` and named `test_<module>.py`.
- Fixtures:
  - sample playlists and mp3 filename fixtures stored in `examples/`.
  - Tests must reference fixtures by relative path from repository root.
- Test execution (Ubuntu venv):
  - `.venv/bin/python -m unittest -v`
- Tests must cover:
  - playlist parsing (including EXTINF preservation)
  - matching logic and tie-breaking
  - atomic write and backup behavior (use temporary directories in tests)
  - CLI analyze and repair dry-run JSON output
  - Atomic-write tests must use local temporary directories, not network filesystems.

---

## 13. Guardrails

- No new third-party dependencies without explicit approval in a dev plan.
- Default implementation must use Python standard library only.
- Each dev plan implements exactly one atomic change.
- Tests must pass locally before committing.
- Commits must follow conventional commit format.

---

## 14. Terminology

**Not in code/tests**  
Means: do not implement, reference, or stub the item until the dev plan step that explicitly introduces it.

---

## 15. Phase 1 completion criteria

Phase 1 is complete when:

- `analyze` produces correct human and JSON reports per schema.
- `repair --dry-run` produces proposals without writing files.
- `repair --auto` writes repaired playlists with timestamped backups in the same directory using the `YYYYMMDD_HHMMSSZ` UTC format.
- Atomic write and backup behavior verified by unit tests.
- Logging is implemented and rotation is configured.
- All unit tests pass locally and in CI.


