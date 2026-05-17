#!/usr/bin/env bash
# Smart status line for Claude Code
# Reads statusLine event JSON from stdin, detects model + context window dynamically.
# Settings.json registers: bash "${CLAUDE_PROJECT_DIR}/.claude/scripts/context-bar.sh"
set -uo pipefail

INPUT=$(cat)

# ─── Extract fields (jq if available, grep fallback) ───
if command -v jq >/dev/null 2>&1; then
  MODEL_NAME=$(echo "$INPUT" | jq -r '.model.display_name // "Claude"')
  MODEL_ID=$(echo "$INPUT"   | jq -r '.model.id // ""')
  CWD=$(echo "$INPUT"        | jq -r '.cwd // ""')
  TRANSCRIPT=$(echo "$INPUT" | jq -r '.transcript_path // ""')
  OUTPUT_STYLE=$(echo "$INPUT" | jq -r '.output_style.name // ""')
else
  pull() { echo "$INPUT" | grep -oE "\"$1\"\s*:\s*\"[^\"]*\"" | head -1 | sed 's/.*"\([^"]*\)"$/\1/'; }
  MODEL_NAME=$(pull display_name); [ -z "$MODEL_NAME" ] && MODEL_NAME="Claude"
  MODEL_ID=$(pull id)
  CWD=$(pull cwd)
  TRANSCRIPT=$(pull transcript_path)
  OUTPUT_STYLE=""
fi

# ─── Detect context limit from model ───
# 1M variants: "1m" in id, "(1M context)" in display name
CTX_LIMIT=200000
LIMIT_LABEL="200k"
if echo " $MODEL_NAME $MODEL_ID " | grep -qiE '\[1m\]|\b1m\b|\(1M[ _]context\)|-1m'; then
  CTX_LIMIT=1000000
  LIMIT_LABEL="1M"
fi
# Haiku has 200k still. Future-proof if Haiku-1M lands.

# ─── Compute current usage from transcript ───
TOKENS_USED=0
if [ -f "$TRANSCRIPT" ]; then
  if command -v jq >/dev/null 2>&1; then
    # Most recent assistant message's input_tokens = current context size
    TOKENS_USED=$(tac "$TRANSCRIPT" 2>/dev/null \
      | jq -r 'select(.message.usage.input_tokens != null) | .message.usage.input_tokens' 2>/dev/null \
      | head -1)
    [ -z "$TOKENS_USED" ] && TOKENS_USED=0
  else
    # Rough fallback: bytes/4
    TOKENS_USED=$(( $(wc -c < "$TRANSCRIPT") / 4 ))
  fi
fi

# Add cache_read tokens too (they count toward context)
if command -v jq >/dev/null 2>&1 && [ -f "$TRANSCRIPT" ]; then
  CACHE_READ=$(tac "$TRANSCRIPT" 2>/dev/null \
    | jq -r 'select(.message.usage.cache_read_input_tokens != null) | .message.usage.cache_read_input_tokens' 2>/dev/null \
    | head -1)
  [ -n "$CACHE_READ" ] && TOKENS_USED=$((TOKENS_USED + CACHE_READ))
fi

# ─── Percent + bar ───
PCT=$(( TOKENS_USED * 100 / CTX_LIMIT ))
[ "$PCT" -gt 100 ] && PCT=100

BAR_FULL=$(( PCT / 10 ))
BAR_EMPTY=$(( 10 - BAR_FULL ))
BAR=""
for ((i=0; i<BAR_FULL; i++)); do BAR+="█"; done
for ((i=0; i<BAR_EMPTY; i++)); do BAR+="░"; done

# Color by percent (green < 50, yellow 50-75, red > 75)
if   [ "$PCT" -lt 50 ]; then C=$'\033[32m'   # green
elif [ "$PCT" -lt 75 ]; then C=$'\033[33m'   # yellow
else                         C=$'\033[31m'   # red
fi
R=$'\033[0m'
DIM=$'\033[2m'
BOLD=$'\033[1m'

# ─── Format helpers ───
fmt_tok() {
  local n=$1
  if   [ "$n" -ge 1000000 ]; then printf "%.1fM" "$(awk "BEGIN{print $n/1000000}")"
  elif [ "$n" -ge 1000 ];    then printf "%dk"   "$(( n / 1000 ))"
  else                            printf "%d"    "$n"
  fi
}
USED_FMT=$(fmt_tok "$TOKENS_USED")

# ─── Git branch ───
BRANCH=""
if [ -n "$CWD" ] && [ -d "$CWD" ]; then
  BRANCH=$(cd "$CWD" 2>/dev/null && git symbolic-ref --short HEAD 2>/dev/null || echo "")
fi
[ -z "$BRANCH" ] && BRANCH="—"

# ─── Dir basename ───
DIR=$(basename "${CWD:-.}")

# ─── Output ───
# Single line: model | dir | branch | bar pct | style hint
printf "%s🤖 %s%s %s│%s 📁 %s %s│%s 🔀 %s %s│%s %s%s%s %s/%s (%d%%)" \
  "$BOLD" "$MODEL_NAME" "$R" \
  "$DIM" "$R" "$DIR" \
  "$DIM" "$R" "$BRANCH" \
  "$DIM" "$R" \
  "$C" "$BAR" "$R" "$USED_FMT" "$LIMIT_LABEL" "$PCT"

# Optional: output style indicator if non-default
if [ -n "$OUTPUT_STYLE" ] && [ "$OUTPUT_STYLE" != "default" ] && [ "$OUTPUT_STYLE" != "null" ]; then
  printf " %s│%s 🎨 %s" "$DIM" "$R" "$OUTPUT_STYLE"
fi

# No newline — Claude Code's statusLine wants single line