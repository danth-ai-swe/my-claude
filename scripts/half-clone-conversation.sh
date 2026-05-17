#!/usr/bin/env bash
# Half-clone: chỉ giữ nửa sau hội thoại (YK pattern, docx §4.5)
set -euo pipefail
SRC="${1:?Usage: half-clone-conversation.sh <session.jsonl>}"
TS=$(date +%Y%m%d-%H%M%S)
DEST="${SRC%.jsonl}-halfclone-$TS.jsonl"
LINES=$(wc -l < "$SRC")
HALF=$((LINES / 2))
tail -n "$HALF" "$SRC" > "$DEST"
echo "[HALF-CLONE] kept $HALF/$LINES lines → $DEST"
