#!/usr/bin/env bash
set -euo pipefail

# sync-agents.sh
#
# Symlink agent markdown files from ~/.agent/opencode_agents/
# into the target runtime's agents dir so the runtime discovers them.
#
# OpenCode discovers agents at:
#   ~/.config/opencode/agents/<name>.md   (global)
#   .opencode/agents/<name>.md            (project)
# This repo keeps agents in ~/.agent/opencode_agents/, so we link them in.
#
# Claude Code discovers agents at:
#   ~/.claude/agents/<name>.md
# Use --runtime claude to link into that dir instead. Agent defs must use the
# target runtime's frontmatter schema; run with --strict to flag mismatches.
#
# RUN: ~/.agent/opencode_agents/sync-agents.sh
# Options: -n/--dry-run, -f/--force, --runtime, --source, --target, --strict, -h/--help

SOURCE="$(cd "$(dirname "$0")" && pwd)"
RUNTIME="opencode"
SOURCE_OVERRIDE=""
TARGET_OVERRIDE=""
TARGET=""

DRY_RUN=false
FORCE=false
STRICT=false

usage() {
  cat <<'EOF'
Usage: sync-agents.sh [options]
  -n, --dry-run            print actions without executing
  -f, --force              resolve conflicts (backup real files) and clean orphans
      --runtime RUNTIME    opencode (default) | claude
      --source DIR         source dir (default: script dir)
      --target DIR         explicit target dir (overrides --runtime)
      --strict             fail on frontmatter validation warnings
  -h, --help               show this help
EOF
}

resolve_target() {
  if [ -n "$TARGET_OVERRIDE" ]; then TARGET="$TARGET_OVERRIDE"; return; fi
  case "$RUNTIME" in
    opencode) TARGET="$HOME/.config/opencode/agents" ;;
    claude)   TARGET="$HOME/.claude/agents" ;;
    *) echo "Unknown runtime: $RUNTIME" >&2; exit 1 ;;
  esac
}

while [ $# -gt 0 ]; do
  case "$1" in
    -n|--dry-run) DRY_RUN=true ;;
    -f|--force) FORCE=true ;;
    --runtime) shift; RUNTIME="${1:-}" ;;
    --source) shift; SOURCE_OVERRIDE="${1:-}" ;;
    --target) shift; TARGET_OVERRIDE="${1:-}" ;;
    --strict) STRICT=true ;;
    -h|--help) usage; exit 0 ;;
    *) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
  esac
  shift
done

if [ -n "$SOURCE_OVERRIDE" ]; then
  SOURCE="$SOURCE_OVERRIDE"
fi

if [ ! -d "$SOURCE" ]; then
  echo "Source directory not found: $SOURCE" >&2
  exit 1
fi

resolve_target

summary_ok=0
summary_new=0
summary_conflict=0
summary_fixed=0
summary_orphan=0
summary_cleaned=0
summary_warn=0

timestamp="$(date +%Y%m%d%H%M%S)"

run() {
  if $DRY_RUN; then
    printf '  [DRY-RUN]'; printf ' %q' "$@"; echo
  else
    "$@"
  fi
}

validate_agent() {
  local f="$1" mode
  grep -q '^description:' "$f" || { echo "  [WARN]    $(basename "$f") -> missing 'description'"; return 1; }
  grep -q '^permissions:' "$f" && { echo "  [WARN]    $(basename "$f") -> legacy 'permissions' key; use 'permission'"; return 1; }
  mode="$(sed -n 's/^mode:[[:space:]]*//p' "$f" | head -n1)"
  case "$mode" in
    ""|primary|subagent|all) ;;
    *) echo "  [WARN]    $(basename "$f") -> invalid mode '$mode'"; return 1 ;;
  esac
  return 0
}

echo "=== SOURCE: $SOURCE ==="
echo "=== TARGET: $TARGET ==="

if [ ! -d "$TARGET" ]; then
  echo "  Creating target directory..."
  run mkdir -p "$TARGET"
fi

# Validate frontmatter before touching the target
for agent_file in "$SOURCE"/*.md; do
  [ -e "$agent_file" ] || continue
  validate_agent "$agent_file" || summary_warn=$((summary_warn + 1))
done

if $STRICT && [ "$summary_warn" -gt 0 ]; then
  echo ""
  echo "  [STRICT]  $summary_warn validation warning(s); aborting before linking" >&2
  exit 3
fi

sync_agent() {
  local agent_file="$1"
  local agent
  agent="$(basename "$agent_file")"
  local target_ent="$TARGET/$agent"

  if [ -L "$target_ent" ]; then
    local link_target
    link_target="$(readlink "$target_ent")"
    if [ "$link_target" = "$agent_file" ]; then
      echo "  [OK]      $agent -> already synced"
      summary_ok=$((summary_ok + 1))
    else
      echo "  [CONFLICT] $agent -> symlink points elsewhere: $link_target"
      summary_conflict=$((summary_conflict + 1))
      if $FORCE; then
        run rm "$target_ent"
        run ln -s "$agent_file" "$target_ent"
        echo "     -> [FIXED] replaced symlink"
        summary_fixed=$((summary_fixed + 1))
      fi
    fi
  elif [ -e "$target_ent" ]; then
    echo "  [CONFLICT] $agent -> real file exists"
    summary_conflict=$((summary_conflict + 1))
    if $FORCE; then
      local bak="$target_ent.bak.$timestamp"
      run mv "$target_ent" "$bak"
      run ln -s "$agent_file" "$target_ent"
      echo "     -> [FIXED] backed up as $(basename "$bak")"
      summary_fixed=$((summary_fixed + 1))
    fi
  else
    echo "  [NEW]     $agent -> linking"
    summary_new=$((summary_new + 1))
    run ln -s "$agent_file" "$target_ent"
  fi
}

for agent_file in "$SOURCE"/*.md; do
  [ -e "$agent_file" ] || continue
  sync_agent "$agent_file"
done

# Remove dead symlinks in target pointing to deleted source files.
# Process substitution keeps counters in the parent shell; a pipe would run
# the loop in a subshell and drop the increments.
while IFS= read -r orphan; do
  name="$(basename "$orphan")"
  link_target="$(readlink "$orphan")"
  case "$link_target" in
    "$SOURCE"/*)
      echo "  [ORPHAN]  $name -> source deleted: $link_target"
      summary_orphan=$((summary_orphan + 1))
      if $FORCE; then
        run rm "$orphan"
        echo "     -> [CLEANED] removed dead symlink"
        summary_cleaned=$((summary_cleaned + 1))
      fi
      ;;
    *) ;;
  esac
done < <(find -L "$TARGET" -maxdepth 1 -type l 2>/dev/null || true)

echo ""
echo "=== SUMMARY ==="
echo "  [OK]      $summary_ok already synced"
echo "  [NEW]     $summary_new symlinks created"
echo "  [CONFLICT] $summary_conflict conflicts found"
echo "  [FIXED]   $summary_fixed conflicts resolved"
echo "  [ORPHAN]  $summary_orphan dead symlinks found"
echo "  [CLEANED] $summary_cleaned dead symlinks removed"
echo "  [WARN]    $summary_warn validation warnings"

# Exit nonzero when conflicts remain unresolved, so callers/CI can detect drift
if [ "$summary_conflict" -gt "$summary_fixed" ]; then
  exit 2
fi
