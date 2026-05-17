#!/usr/bin/env bash
# Clone full conversation with new UUID (docx §4.5)
set -euo pipefail
SRC="${1:?Usage: clone-conversation.sh <session.jsonl>}"
TS=$(date +%Y%m%d-%H%M%S)
DEST="${SRC%.jsonl}-cloned-$TS.jsonl"
cp "$SRC" "$DEST"
echo "[CLONED] $DEST"
