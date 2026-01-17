#!/usr/bin/env bash

set -euo pipefail

# -----------------------------
# Helpers
# -----------------------------

log() {
  printf "\n[setup] %s\n" "$1"
}

fail() {
  printf "\n[error] %s\n" "$1" >&2
  exit 1
}

# -----------------------------
# Resolve project root
# -----------------------------

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_ROOT="$(cd "$SCRIPT_DIR/.." && pwd)"

cd "$PROJECT_ROOT" || fail "Unable to cd to project root"

log "Project root detected at: $PROJECT_ROOT"

# -----------------------------
# Sanity checks
# -----------------------------

command -v python3 >/dev/null 2>&1 || fail "python3 not found"
command -v python3 -m venv >/dev/null 2>&1 || fail "python3-venv not available"

# -----------------------------
# Directory structure
# -----------------------------

log "Creating directory structure"

DIRS=(
  "ndpm_core"
  "cli"
  "tests"
  "tests/fixtures"
  "examples"
  "docs"
  "logs"
)

for dir in "${DIRS[@]}"; do
  if [[ ! -d "$dir" ]]; then
    mkdir -p "$dir"
    log "Created directory: $dir"
  else
    log "Directory already exists: $dir"
  fi
done

# -----------------------------
# Python virtual environment
# -----------------------------

if [[ ! -d ".venv" ]]; then
  log "Creating Python virtual environment (.venv)"
  python3 -m venv .venv
else
  log "Virtual environment already exists (.venv)"
fi

# -----------------------------
# .gitignore
# -----------------------------

GITIGNORE=".gitignore"

if [[ ! -f "$GITIGNORE" ]]; then
  log "Creating .gitignore"

  cat > "$GITIGNORE" <<'EOF'
# Python
__pycache__/
*.py[cod]
*.pyo
*.pyd

# Virtual environments
.venv/
venv/

# Logs
logs/
*.log

# Test artifacts
.coverage
.pytest_cache/

# OS
.DS_Store
Thumbs.db

# Editors
.vscode/
.idea/
EOF

else
  log ".gitignore already exists"
fi

# -----------------------------
# requirements.txt
# -----------------------------

if [[ ! -f "requirements.txt" ]]; then
  log "Creating placeholder requirements.txt"
  touch requirements.txt
else
  log "requirements.txt already exists"
fi

# -----------------------------
# README.md
# -----------------------------

if [[ ! -f "README.md" ]]; then
  log "Creating placeholder README.md"

  cat > README.md <<'EOF'
# Navidrome Playlist Manager — Core (CLI)

Phase 1: CLI-first playlist repair engine designed for future web integration.

See docs/ for development plans.
EOF

else
  log "README.md already exists"
fi

# -----------------------------
# Final message
# -----------------------------

log "Setup complete"

log "Next steps:"
log "  source .venv/bin/activate"
log "  create docs/dev_plan1.md"
log "  begin Codex-driven development"
