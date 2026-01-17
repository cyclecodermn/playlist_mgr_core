Phase 1 Playlist Manager — Development Plan (Tight, Incremental)

**Overall Projext Goal:** Implement playlist read parsing in `ndpm_core` with unit tests and minimal fixtures (one atomic change).


Step 1: Playlist read parsing in core (checkpoint)
Implement ndpm_core playlist read logic and return the required entry dict shape (not in CLI).
Handle UTF-8 BOM stripping, NFC normalization, and LF/CRLF input (not in CLI).
Preserve EXTINF association and ignore empty lines; keep comment lines only if preserve_comments=True (not in CLI).
Output: core read function parses playlists per spec without CLI coupling.

Test: unit test covers EXTINF round-trip, comments, empty lines, and path normalization.

Step 2: Path normalization and resolution rules (checkpoint)
Resolve relative vs absolute paths against the playlist parent directory (not in CLI).
Populate relative_path only when applicable; normalize separators to / (not in CLI).
Normalize absolute_path via realpath(normpath) for determinism (not in CLI).
Output: parsed entries always include consistent path_type, relative_path, and absolute_path.

Test: fixtures validate relative and absolute path cases inside and outside the playlist directory.

Step 3: Fixtures and tests expansion (checkpoint)
Add minimal fixtures in examples/ for BOM+CRLF, EXTINF+track, comments, and mixed path types (not in code).
Write test_playlist_io.py with focused assertions for each fixture case (not in CLI).
Output: tests lock in parsing behavior for each spec requirement.

Test: .venv/bin/python -m unittest -v passes for the new playlist I/O tests.

Step 4: Errors and edge cases (checkpoint)
Ensure missing or malformed lines do not crash parsing; skip empty lines and retain safe defaults (not in CLI).
Confirm comments are omitted by default unless preserve_comments=True (not in CLI).
Output: parsing is robust and predictable on imperfect input.

Test: add a fixture with mixed comments and blank lines; assert no exceptions and correct entry count.

Step 5: Documentation alignment (checkpoint)
Document the read_playlist function contract and data shape in module docstrings (not in README).
Note UTF-8, NFC, and path normalization behavior in inline comments where non-obvious (not in README).
Output: core API expectations are clear for future steps.

Test: review only; no new tests required.

Step 6: Final verification (final checkpoint)
Run full unit test suite with .venv/bin/python -m unittest -v.
Output: playlist parsing behavior and tests are stable for subsequent dev plans.

Guardrails (apply to every step)
Always run tests using the project venv’s interpreter: .venv/bin/python -m unittest -v.
Change only what the step requires.
No new dependencies.
If unsure, stop at the checkpoint and ask.