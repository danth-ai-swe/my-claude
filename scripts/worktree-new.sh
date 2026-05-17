#!/usr/bin/env bash
# Create a new git worktree + launch Claude Code instance
# Reference: §6.2 from "Báo cáo toàn diện Claude Code"
#
# Worktrees enable parallel work without git conflicts. Mỗi worktree có:
# - Working directory độc lập
# - Branch riêng (auto-created)
# - .claude/ symlinked từ main (shared rules + skills)
#
# Usage:
#   bash scripts/worktree-new.sh <branch-name> [base-branch]
#   bash scripts/worktree-new.sh feature-x
#   bash scripts/worktree-new.sh hotfix-auth main
#
# Output:
#   ../<repo>-<branch>/  ← worktree, ready for `cd && claude`
set -euo pipefail

BRANCH="${1:-}"
BASE="${2:-$(git symbolic-ref --short HEAD 2>/dev/null || echo main)}"

if [ -z "$BRANCH" ]; then
  cat <<EOF
Usage: $0 <branch-name> [base-branch]

Examples:
  $0 feature-payments              # from current branch
  $0 hotfix-auth main              # from main
  $0 refactor-db develop           # from develop

Active worktrees:
EOF
  git worktree list 2>/dev/null || echo "  (not in a git repo)"
  exit 1
fi

# Validate we're in a git repo
if ! git rev-parse --git-dir >/dev/null 2>&1; then
  echo "[X] Not in a git repository"
  exit 1
fi

REPO_ROOT="$(git rev-parse --show-toplevel)"
REPO_NAME="$(basename "$REPO_ROOT")"
PARENT_DIR="$(dirname "$REPO_ROOT")"
WORKTREE_DIR="$PARENT_DIR/${REPO_NAME}-${BRANCH}"

if [ -d "$WORKTREE_DIR" ]; then
  echo "[X] Worktree directory already exists: $WORKTREE_DIR"
  echo "    Use 'git worktree remove' first, or pick a different branch name."
  exit 1
fi

# Check if branch already exists
if git show-ref --verify --quiet "refs/heads/$BRANCH"; then
  echo "[INFO] Branch '$BRANCH' already exists - checking it out in new worktree"
  git worktree add "$WORKTREE_DIR" "$BRANCH"
else
  echo "[INFO] Creating new branch '$BRANCH' from '$BASE'"
  git worktree add -b "$BRANCH" "$WORKTREE_DIR" "$BASE"
fi

# Symlink .claude/ from main repo (so rules + skills are shared)
if [ -d "$REPO_ROOT/.claude" ] && [ ! -e "$WORKTREE_DIR/.claude" ]; then
  # On Windows, ln -s may need admin or Developer Mode enabled
  if ln -s "$REPO_ROOT/.claude" "$WORKTREE_DIR/.claude" 2>/dev/null; then
    echo "[OK] Symlinked .claude/ from main repo"
  else
    echo "[WARN] Symlink failed (Windows? Run as admin or enable Developer Mode)"
    echo "       Falling back to copy:"
    cp -r "$REPO_ROOT/.claude" "$WORKTREE_DIR/.claude"
    echo "[OK] Copied .claude/ (note: changes won't sync back to main)"
  fi
fi

cat <<EOF

══════════════════════════════════════════════════════
  Worktree ready
══════════════════════════════════════════════════════
  Path:   $WORKTREE_DIR
  Branch: $BRANCH  (from $BASE)
══════════════════════════════════════════════════════

Next steps:
  cd "$WORKTREE_DIR"
  claude

Cleanup later (when done):
  git worktree remove "$WORKTREE_DIR"
  git branch -d "$BRANCH"

Cascade tip: keep max 3-4 worktrees parallel for sustainable cognitive load.
List all: git worktree list
EOF
