#!/usr/bin/env bash
#
# restore.sh — run on the NEW machine.
# Extracts the bundle into ~/.claude and, if your username/home changed,
# offers to remap the path-keyed memory directories so they load correctly.
#
# Usage: ./restore.sh [path-to-claude-migrate.tar.gz]
#
set -euo pipefail

TARBALL="${1:-$HOME/claude-migrate.tar.gz}"

if [[ ! -f "$TARBALL" ]]; then
  echo "error: bundle not found: $TARBALL" >&2
  echo "usage: $0 [path-to-claude-migrate.tar.gz]" >&2
  exit 1
fi

# Resolve to an absolute path now, before we cd into $HOME below.
TARBALL="$(cd "$(dirname "$TARBALL")" && pwd)/$(basename "$TARBALL")"

cd "$HOME"

echo "Extracting $TARBALL into $HOME ..."
tar xzf "$TARBALL" -C "$HOME"

# --- Path remap, if needed -------------------------------------------------
# Memory dirs live at  ~/.claude/projects/<encoded-abs-path>/memory
# where <encoded-abs-path> is the project's absolute path with '/' -> '-'.
# If HOME changed, the home portion of that key no longer matches.
enc() { printf '%s' "$1" | sed 's:/:-:g'; }

SRC_HOME=""
if [[ -f "$HOME/.claude-migrate-meta" ]]; then
  # shellcheck disable=SC1090
  source "$HOME/.claude-migrate-meta"
  rm -f "$HOME/.claude-migrate-meta"
fi

if [[ -n "${SRC_HOME:-}" && "$SRC_HOME" != "$HOME" ]]; then
  old_prefix="$(enc "$SRC_HOME")"   # e.g. -home-alice
  new_prefix="$(enc "$HOME")"       # e.g. -home-bob
  echo
  echo "Home changed: '$SRC_HOME' -> '$HOME'"
  echo "Memory dirs are keyed by absolute path and need renaming:"
  echo "    ${old_prefix}-...  ->  ${new_prefix}-..."
  read -r -p "Remap them now? [Y/n] " ans
  if [[ ! "$ans" =~ ^[Nn] ]]; then
    shopt -s nullglob
    for dir in "$HOME/.claude/projects/${old_prefix}"*; do
      base="$(basename "$dir")"
      newbase="${new_prefix}${base#"$old_prefix"}"
      if [[ "$base" != "$newbase" ]]; then
        mv "$dir" "$HOME/.claude/projects/$newbase"
        echo "  renamed $base -> $newbase"
      fi
    done
    echo "Note: this only remaps the HOME portion. If your projects no longer"
    echo "live under the same subpath (e.g. ~/code/...), rename further by hand."
  fi
fi

# --- Checklist -------------------------------------------------------------
cat <<'EOF'

Restore complete. Remaining manual steps:

  1. Log in:           run `claude`  (do NOT copy .credentials.json from the old machine)
  2. Get your code:    git clone your repos into the SAME paths as before
                       (e.g. ~/code/<project>). In-repo docs (CONTEXT.md, docs/adr/)
                       come with the clone.
  3. Reinstall plugins: `/plugin`  (installed_plugins.json lists what you had)
  4. Re-add MCP servers if you use any, e.g.:
                       claude mcp add playwright npx '@playwright/mcp@latest'

Verify a project's memory loaded:
  cd ~/code/<project> && claude
  then ask: "what do you remember about this project?"
EOF
