#!/usr/bin/env bash
# Context audit - đo context bloat trong .claude setup
# Output: ước tính token cho từng nguồn auto-load
set -euo pipefail

CLAUDE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
echo "═══ CONTEXT AUDIT: $CLAUDE_DIR ═══"
echo ""

# Helper: ước tính token (~ 4 chars/token cho English/code, ~ 2.5 cho mixed VN)
estimate_tokens() {
  local file="$1"
  local chars
  chars=$(wc -c < "$file" 2>/dev/null || echo 0)
  echo $((chars / 3))   # conservative
}

# 1. CLAUDE.md (auto-loaded)
echo "[1] CLAUDE.md (AUTO-LOADED at session start):"
for f in "$CLAUDE_DIR/CLAUDE.md" "$HOME/.claude/CLAUDE.md"; do
  if [ -f "$f" ]; then
    lines=$(wc -l < "$f")
    tok=$(estimate_tokens "$f")
    printf "    %4d lines / ~%5d tok  %s\n" "$lines" "$tok" "$f"
  fi
done

# 2. Parent dirs - Claude Code walks up looking for .claude/CLAUDE.md
echo ""
echo "[2] Parent dir .claude/CLAUDE.md (auto-loaded if cd inside):"
PWD_CHECK="$(dirname "$CLAUDE_DIR")"
while [ "$PWD_CHECK" != "/" ] && [ -n "$PWD_CHECK" ]; do
  if [ -f "$PWD_CHECK/.claude/CLAUDE.md" ] && [ "$PWD_CHECK/.claude" != "$CLAUDE_DIR" ]; then
    lines=$(wc -l < "$PWD_CHECK/.claude/CLAUDE.md")
    tok=$(estimate_tokens "$PWD_CHECK/.claude/CLAUDE.md")
    printf "    %4d lines / ~%5d tok  %s/.claude/CLAUDE.md\n" "$lines" "$tok" "$PWD_CHECK"
  fi
  PWD_CHECK="$(dirname "$PWD_CHECK")"
done

# 3. Rules - NOT auto-loaded by default but referenced from CLAUDE.md
echo ""
echo "[3] rules/ — read just-in-time, NOT auto-loaded:"
rules_total=0
rules_files=0
while read -r f; do
  rules_total=$((rules_total + $(estimate_tokens "$f")))
  rules_files=$((rules_files + 1))
done < <(find "$CLAUDE_DIR/rules" -name "*.md" 2>/dev/null)
echo "    $rules_files files, total ~$rules_total tok (only loaded when Read explicitly)"

# 4. MCP servers (BIGGEST culprit usually)
echo ""
echo "[4] MCP servers in .claude/.json (~/.claude.json):"
USER_MCP="$HOME/.claude.json"
if [ -f "$USER_MCP" ]; then
  if command -v jq >/dev/null; then
    count=$(jq '.mcpServers | length' "$USER_MCP" 2>/dev/null || echo "?")
    echo "    $count MCP servers enabled in user config"
    if [ "$count" != "?" ] && [ "$count" -gt 10 ]; then
      echo "    ⚠️  WARNING: > 10 MCPs → likely 30-50k tok overhead!"
      echo "       Disable unused MCPs in ~/.claude.json or set"
      echo "       'disabledMcpServers' in project .claude/settings.json"
    fi
    echo ""
    echo "    Enabled servers:"
    jq -r '.mcpServers | keys[]' "$USER_MCP" 2>/dev/null | sed 's/^/      - /' || echo "    (jq error)"
  else
    grep -oE '"[a-zA-Z0-9_-]+"\s*:\s*\{' "$USER_MCP" | head -20
  fi
else
  echo "    No $USER_MCP found"
fi

# 5. Tool search
echo ""
echo "[5] ENABLE_TOOL_SEARCH check (lazy MCP loading):"
if [ -f "$CLAUDE_DIR/settings.json" ]; then
  if grep -q '"ENABLE_TOOL_SEARCH"\s*:\s*"true"' "$CLAUDE_DIR/settings.json"; then
    echo "    ✓ ENABLED in settings.json — MCP tools lazy-load"
  else
    echo "    ✗ NOT enabled — add \"ENABLE_TOOL_SEARCH\": \"true\" to settings.json env"
  fi
fi

# 6. Recommendations
echo ""
echo "═══ RECOMMENDATIONS ═══"
echo ""
echo "Để giảm context auto-load:"
echo "  1. Disable MCP không dùng trong ~/.claude.json (giữ < 6-8)"
echo "  2. Verify ENABLE_TOOL_SEARCH=true active"
echo "  3. CLAUDE.md slim ≤ 50 lines (current: $(wc -l < "$CLAUDE_DIR/CLAUDE.md" 2>/dev/null) lines)"
echo "  4. Trong Claude Code gõ /context để xem breakdown chính xác"
echo "  5. Nếu vẫn cao: chạy 'export DISABLE_AUTOUPDATER=1' + restart"
