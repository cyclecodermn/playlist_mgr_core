#!/usr/bin/env bash

set -euo pipefail

log() {
  printf "\n[rename] %s\n" "$1"
}

fail() {
  printf "\n[error] %s\n" "$1" >&2
  exit 1
}

# ---------------------------------------
# Resolve project root
# ---------------------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT" || fail "Unable to cd to project root"

log "Project root detected at: $PROJECT_ROOT"

# ---------------------------------------
# Check for existing directories
# ---------------------------------------

if [[ ! -d "cli" ]]; then
  log "Directory 'cli/' does not exist. Nothing to rename."
  exit 0
fi

if [[ -d "bin" ]]; then
  fail "Directory 'bin/' already exists. Aborting to avoid overwriting."
fi

# ---------------------------------------
# Perform rename
# ---------------------------------------

log "Renaming 'cli/' to 'bin/'"
mv cli bin

log "Rename complete"

# ---------------------------------------
# Optional: verify contents
# ---------------------------------------

if [[ -d "bin" ]]; then
  log "'bin/' directory now contains:"
  ls -1 bin
else
  fail "Rename failed: 'bin/' directory not found after mv"
fi

log "Directory structure updated successfully"
