# dev_plan1.md  
*(Phase 1 — Initial Development Plan)*

---

## 1. Overview

This development plan defines the first incremental steps for building the CLI‑first Navidrome Playlist Repair tool. Each step is atomic, testable, and designed for Codex to implement safely. All items marked **“not in code/tests”** must not appear in code or tests until the step that implements them.

---

## 2. Incremental Development Steps

### **Step 1 — Create root entrypoint `plmgr.py` (checkpoint)**  
- Create `plmgr.py` at project root (not in code/tests).  
- `plmgr.py` must import `main()` from `bin/ndpm.py` (not in code/tests).  
- Add minimal argument dispatch that prints help text when run with no arguments (not in code/tests).  
**Test:** Running `python plmgr.py --help` returns exit code 0.

---

### **Step 2 — Create `bin/` command module structure (checkpoint)**  
- Create directory `bin/` with `__init__.py` and `ndpm.py` (not in code/tests).  
- `ndpm.py` must define a `main()` function that sets up argparse with subcommands: `analyze`, `repair`, `sync` (not in code/tests).  
- No functional logic yet; only argument parsing stubs (not in code/tests).  
**Test:** Running `python plmgr.py analyze --help` prints subcommand help.

---

### **Step 3 — Implement playlist loading in `ndpm_core/playlist_io.py` (checkpoint)**  
- Add function `load_playlist(path)` that:  
  - reads `.m3u` file  
  - strips BOM  
  - normalizes to NFC  
  - returns list of track paths (not in code/tests)  
- Add function `write_playlist(path, tracks)` that writes UTF‑8 LF‑terminated `.m3u` (not in code/tests).  
**Test:** Round‑trip load → write → load yields identical track list.

---

### **Step 4 — Implement atomic write + backup utility (checkpoint)**  
- Add `atomic_write_with_backup(path, new_content)` to `ndpm_core/playlist_io.py` (not in code/tests).  
- Behavior:  
  - create timestamped backup  
  - write temp file in same directory  
  - fsync  
  - atomic replace  
**Test:** After running, backup exists and final file contains new content.

---

### **Step 5 — Implement matching engine skeleton (checkpoint)**  
- Add `best_match(target, candidates)` to `ndpm_core/matching.py` (not in code/tests).  
- Use Levenshtein distance or placeholder scoring until full logic added (not in code/tests).  
- Return `{candidate, score}` dict.  
**Test:** For identical strings, score == 0 and candidate == target.

---

### **Step 6 — Implement `analyze` command (checkpoint)**  
- In `bin/ndpm.py`, implement `analyze` to:  
  - load playlist  
  - scan directory for `.mp3` files  
  - compute missing entries  
  - compute best matches  
  - print JSON or human report (not in code/tests)  
**Test:** Running `plmgr.py analyze examples/sample.m3u --json` prints valid JSON.

---

### **Step 7 — Implement `repair --dry-run` (checkpoint)**  
- Add dry‑run repair logic in `bin/ndpm.py` (not in code/tests).  
- Use matching engine to propose replacements.  
- Do not write files yet.  
**Test:** Dry‑run prints proposed replacements without modifying playlist.

---

## 3. Rules / Guardrails

- Always run tests using the venv interpreter:  
  `.venv/bin/python -m unittest -v`  
- Change only what the current step requires.  
- No new dependencies unless explicitly added in a dev plan step.  
- No JavaScript or UI redesign in Phase 1.  
- Preserve this dev plan format exactly when generating new plans.  
- Codex must output only the plan text when creating new dev plans.  
- “Not in code/tests” means: planning only; do not implement until the step that requires it.

---

## 4. Completion Criteria for dev_plan1

This plan is complete when:

- `plmgr.py` exists and dispatches to `bin/ndpm.py`  
- `bin/ndpm.py` provides argparse stubs  
- `playlist_io` supports load/write + atomic write + backup  
- `matching.py` provides a basic scoring function  
- `analyze` and `repair --dry-run` stubs exist and run without errors  
- All tests for these steps pass  

