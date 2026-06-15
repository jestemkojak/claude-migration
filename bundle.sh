#!/usr/bin/env bash
#
# bundle.sh — run on the OLD machine.
# Packages your Claude Code config + custom skills + per-project MEMORIES
# into a single tarball you copy to the new machine.
#
# Usage:
#   ./bundle.sh [--with-history] [output.tar.gz]
#
#   --with-history   also include conversation transcripts (the *.jsonl files
#                    under ~/.claude/projects/<path>/) so `claude --resume`
#                    works on the new machine. Much larger; off by default.
#
# Deliberately EXCLUDED:
#   - session transcripts (conversation history)   -> unless --with-history
#   - .credentials.json (auth token)               -> log in fresh instead
#   - caches / daemon / runtime state              -> regenerated automatically
#   - in-repo docs (CONTEXT.md, docs/adr/, ...)     -> travel with `git clone`
#
set -euo pipefail

WITH_HISTORY=0
OUT=""
for arg in "$@"; do
  case "$arg" in
    --with-history) WITH_HISTORY=1 ;;
    -h|--help)
      sed -n '3,17p' "$0" | sed 's/^# \{0,1\}//'
      exit 0 ;;
    -*) echo "error: unknown option: $arg" >&2; exit 1 ;;
    *)  OUT="$arg" ;;
  esac
done
OUT="${OUT:-$HOME/claude-migrate.tar.gz}"

CLAUDE_DIR="$HOME/.claude"

if [[ ! -d "$CLAUDE_DIR" ]]; then
  echo "error: $CLAUDE_DIR not found — is Claude Code installed for this user?" >&2
  exit 1
fi

cd "$HOME"

# Collect the paths that actually exist (skip silently if missing).
include=()
for p in \
  ".claude/settings.json" \
  ".claude/CLAUDE.md" \
  ".claude/keybindings.json" \
  ".claude/statusline.sh" \
  ".claude/skills" \
  ".claude/plugins/installed_plugins.json" \
  ".claude/plugins/known_marketplaces.json"
do
  [[ -e "$p" ]] && include+=("$p")
done

mem_count=0
if [[ "$WITH_HISTORY" -eq 1 ]]; then
  # Whole project dirs: conversation transcripts (*.jsonl) AND memory/.
  if [[ -d ".claude/projects" ]]; then
    include+=(".claude/projects")
    mem_count=$(find .claude/projects -type d -name memory \
                  -exec sh -c '[ -n "$(ls -A "$1")" ]' _ {} \; -print 2>/dev/null | wc -l)
  fi
else
  # Memory only (the critical part); skip transcripts and empty memory dirs.
  while IFS= read -r d; do
    if [[ -n "$(ls -A "$d" 2>/dev/null)" ]]; then
      include+=("$d")
      mem_count=$((mem_count + 1))
    fi
  done < <(find .claude/projects -type d -name memory 2>/dev/null)
fi

if [[ ${#include[@]} -eq 0 ]]; then
  echo "error: nothing to bundle." >&2
  exit 1
fi

# Record the source HOME so the restore script can remap path-keyed memory
# dirs if the new machine uses a different username/home.
META=".claude-migrate-meta"
{
  echo "SRC_HOME=$HOME"
  echo "SRC_USER=$(id -un)"
  echo "CREATED=$(date -Iseconds)"
} > "$HOME/$META"
include+=("$META")

echo "Bundling the following into: $OUT"
[[ "$WITH_HISTORY" -eq 1 ]] && echo "  (including conversation history)"
printf '  %s\n' "${include[@]}"
echo

tar czf "$OUT" "${include[@]}"
rm -f "$HOME/$META"

size=$(du -h "$OUT" | cut -f1)
echo
echo "Done. Created $OUT ($size) with memories from $mem_count project(s)."
[[ "$WITH_HISTORY" -eq 1 ]] && echo "Conversation history included — \`claude --resume\` will work after restore."
echo "Copy it to the new machine and run restore.sh there."
