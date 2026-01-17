# design_doc_v3.md  
## Phase 1 Design Document — CLI‑First Navidrome Playlist Repair

---

## 1. Document purpose and scope

This document defines **requirements, behavior, constraints, and architecture** for Phase 1 of a CLI‑first playlist repair tool for Navidrome.  
It is written for automated development with Codex running in an Ubuntu + VS Code environment.

This document **does not** contain development steps. All dev steps must be authored separately as `docs/dev_plan<N>.md`.

---

## 2. Encoding and formatting requirements

- File encoding: UTF-8 (no BOM).  
- Line endings: LF.  
- Punctuation: ASCII only.  
- Do not use smart quotes, em dashes, arrows, or non‑ASCII symbols.

---

## 3. Project layout

Project root (Ubuntu):

```
/home/<user>/dev/playlist_mgr_core
```

Directory layout:

- `plmgr.py` — root CLI entrypoint  
- `bin/` — CLI command implementations (argument parsing, UX)  
- `ndpm_core/` — pure library code (playlist I/O, matching, atomic write, Navidrome API)  
- `tests/` — unit tests (unittest)  
- `examples/` — test fixtures (sample playlists and mp3 files)  
- `scripts/` — setup and helper scripts  
- `docs/` — design documents and dev plans

---

## 4. Execution model and separation of concerns

### Root entrypoint

- `plmgr.py` is the single executable entrypoint used during development and testing.
- It delegates to command handlers implemented in `bin/`.

### Command layer (`bin/`)

- Responsibilities: argument parsing, user interaction, output formatting.
- Must not implement business logic or perform low‑level file operations directly; it must call `ndpm_core` functions.

### Core library (`ndpm_core/`)

- Responsibilities: playlist parsing, matching logic, atomic write and backup logic, Navidrome API interaction.
- Must contain pure, unit‑testable functions.
- Must not perform CLI printing or prompt for user input.

---

## 5. Playlist I/O semantics

### General

- All playlist I/O operates under UTF‑8 encoding.
- Strip UTF‑8 BOM if present.
- Normalize Unicode to NFC on read and write.
- Accept both LF and CRLF on read; always write LF (`\n`).

### Reading playlists

- Input: path to `.m3u` file.
- Parse rules:
  - Preserve EXTINF metadata lines and associate them with the following track path.
  - Treat lines starting with `#` that are not EXTINF as comments; preserve them in memory but they are not required to be written back unless explicitly preserved by caller.
  - Ignore empty lines.
- Path handling:
  - Return a list of entries where each entry is a dict:
    ```
    {
      "index": integer,            # zero-based index in playlist file order
      "raw_path": "string",        # path string as found in file
      "path_type": "relative" | "absolute",
      "relative_path": "string",   # relative to playlist parent directory if convertible
      "extinf": "string|null"      # associated EXTINF line if present
    }
    ```
  - `relative_path` is set when `raw_path` is relative or when an absolute path is inside the playlist parent directory; otherwise `relative_path` is `null`.
  - Path separators in `relative_path` must use `/`.

### Writing playlists

- Encoding: UTF‑8.
- Line endings: LF (`\n`) on all platforms.
- Write behavior:
  - By default, write track paths as **relative paths** relative to the playlist parent directory.
  - If an entry had an absolute path that is outside the playlist parent directory and the caller requests preservation, write the original `raw_path`; otherwise reject or convert per caller policy.
  - Preserve associated EXTINF lines for entries that had them.
  - Do not write unrelated comment lines unless explicitly requested by the caller.

---

## 6. Matching engine

### Candidate discovery

- Default candidate directory: the playlist file parent directory.
- File types: files with extension `.mp3` (case‑insensitive match of extension).
- Discovery mode: non‑recursive by default.
- Discovery is configurable via CLI flags or config to use a different directory and to enable recursive scanning.

### Normalization for matching

- For scoring, compare filenames after:
  - Unicode NFC normalization
  - Stripping file extensions for name comparison (extension preserved for candidate path)
  - Lowercasing for comparison only (matching is case‑insensitive for scoring)

### Scoring algorithm

- Use Python standard library only: `difflib.SequenceMatcher` ratio.
- Score definition:
  - float in range `[0.0, 1.0]`
  - higher is better
  - `1.0` indicates exact match
- Default minimum similarity threshold: `0.80` (configurable via CLI `--threshold`).
- If no candidate has score >= threshold, return `None` for that missing entry.

### Tie‑breaking

- If multiple candidates have equal score:
  1. Prefer the candidate with the shortest basename (filename without directory).
  2. If still tied, prefer lexicographically smaller basename.
- All tie‑breaking is deterministic.

---

## 7. Atomic write and backup semantics

### Backup naming and location

- Backups are created in the **same directory** as the playlist.
- Backup filename format:
  ```
  <playlist_basename>.m3u.bak_YYYYMMDD_HHMMSSZ
  ```
  where timestamp is in UTC and suffixed with `Z`.
- Collision handling:
  - If a backup with the same name exists, append `_n` where `n` is the smallest positive integer that yields a non‑existing filename.

### Atomic write procedure

1. Create temp file in same directory (use `tempfile.NamedTemporaryFile(dir=playlist_dir, delete=False)`).
2. Write new content to temp file.
3. Flush and call `os.fsync()` on the temp file descriptor.
4. Call `os.replace(temp_path, playlist_path)` to atomically replace the original.
5. Ensure backup exists before step 1 completes.

### Failure and filesystem caveats

- If `os.replace()` fails:
  - Attempt to remove temp file.
  - Leave original file unchanged.
  - Report error to caller.
- Note: network filesystems (NFS, SMB) may not guarantee atomic replace semantics. In such environments:
  - Detect non‑POSIX behavior if possible and fall back to: write temp file, copy content to original path, and verify checksum; document that atomicity is best‑effort on non‑local filesystems.

---

## 8. CLI command behavior and UX

### Common flags

- `--json` : output machine‑readable JSON.
- `--dry-run` : do not write files; only propose changes.
- `--threshold <float>` : similarity threshold in `[0.0,1.0]`; default `0.80`.
- `--recursive` : enable recursive candidate discovery (optional).

### analyze

- Input: playlist path.
- Behavior:
  - Load playlist entries.
  - Discover candidate `.mp3` files per discovery rules.
  - For each missing entry (no matching file at the path), compute up to 3 best candidates with scores.
- Output:
  - Human report by default.
  - JSON when `--json` is specified (see JSON schema).

### repair

- Modes:
  - `--dry-run` : propose replacements only.
  - `--auto` : apply replacements automatically when `score >= threshold`.
  - `--interactive` : prompt per missing entry.
- Interactive UX:
  - For each missing entry, display index, original path, and up to 3 candidates with scores.
  - Prompt options:
    - `y` : apply this candidate
    - `n` : skip this entry
    - `a` : apply this candidate and apply same decision automatically for remaining entries with equal candidate basename and score >= threshold
    - `s` : show next candidate for this entry
    - `q` : abort repair (no writes)
  - `--yes` flag may be provided to accept all auto decisions without prompting.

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
          "path": "string",       # candidate path relative to playlist parent
          "score": number
        }
      ]
    }
  ]
}
```

Rules:

- `candidates` sorted by descending score.
- `candidates` list length <= 3.
- `path` fields are relative to playlist parent directory when possible; otherwise absolute.

---

## 10. Navidrome sync and configuration

### Configuration file

- Location: `~/.ndpm/config.json`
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

- Logging location (development): `playlist_mgr_core/logs/ndpm.log`
- Rotation: daily rotation, retain 5 days.
- Default log level: `INFO`. Use `DEBUG` when `--verbose` is specified.
- Log entries must include UTC timestamp, module name, level, and message.
- Ensure log directory exists before writing.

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
  - matching logic and tie‑breaking
  - atomic write and backup behavior (use temporary directories in tests)
  - CLI analyze and repair dry‑run JSON output

---

## 13. Guardrails

- No new third‑party dependencies without explicit approval in a dev plan.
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
- `repair --auto` writes repaired playlists with timestamped backups in the same directory.
- Atomic write and backup behavior verified by unit tests.
- Logging is implemented and rotation is configured.
- All unit tests pass locally and in CI.

