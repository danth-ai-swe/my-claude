#!/usr/bin/env bash
# Sanitize-skill: scan for prompt-injection patterns trong skill/hook/MCP artifacts.
#
# Reference: §7.4 from "Báo cáo toàn diện Claude Code" (May 2026)
# - Snyk ToxicSkills: 36% of 3,984 public skills contained injection payloads
# - Hidden unicode (zero-width, bidi controls) là vector phổ biến nhất
# - HTML comments + base64 blocks dùng để smuggle directives
#
# Usage:
#   bash scripts/sanitize-skill.sh [PATH]
#   bash scripts/sanitize-skill.sh skills/         # scan all skills
#   bash scripts/sanitize-skill.sh agents/         # scan agents
#   bash scripts/sanitize-skill.sh mcp-configs/    # scan MCP configs
#   bash scripts/sanitize-skill.sh --all           # scan skills + agents + commands + mcp-configs
set -uo pipefail

CLAUDE_DIR="$(cd "$(dirname "$0")/.." && pwd)"
TARGET="${1:-$CLAUDE_DIR/skills}"

if [ "$TARGET" = "--all" ]; then
  TARGETS=("$CLAUDE_DIR/skills" "$CLAUDE_DIR/agents" "$CLAUDE_DIR/commands" "$CLAUDE_DIR/mcp-configs" "$CLAUDE_DIR/hooks")
else
  TARGETS=("$TARGET")
fi

# Check rg availability
if ! command -v rg >/dev/null; then
  echo "[X] ripgrep (rg) not installed — required for sanitize-skill.sh"
  echo "    Install: cargo install ripgrep   OR   choco install ripgrep   OR   brew install ripgrep"
  exit 1
fi

ISSUES=0
report_section() {
  echo ""
  echo "────────────────────────────────────────────────"
  echo "  $1"
  echo "────────────────────────────────────────────────"
}

scan_pattern() {
  local desc="$1" pattern="$2" path="$3" severity="$4"
  local hits
  hits=$(rg -nP --no-heading "$pattern" "$path" 2>/dev/null | head -20)
  if [ -n "$hits" ]; then
    local count
    count=$(echo "$hits" | wc -l)
    echo ""
    echo "  [$severity] $desc — $count match(es) in $(basename "$path")"
    echo "$hits" | head -5 | sed 's/^/      /'
    [ "$count" -gt 5 ] && echo "      ... ($((count - 5)) more)"
    ISSUES=$((ISSUES + count))
  fi
}

for TGT in "${TARGETS[@]}"; do
  if [ ! -d "$TGT" ]; then
    echo "[SKIP] Not a directory: $TGT"
    continue
  fi

  report_section "SCAN: $TGT"

  # 1. Hidden Unicode — zero-width + bidi controls (most common injection vector)
  scan_pattern "Zero-width / bidi control characters" \
    '[\x{200B}\x{200C}\x{200D}\x{2060}\x{FEFF}\x{202A}-\x{202E}\x{206A}-\x{206F}]' \
    "$TGT" "CRITICAL"

  # 2. HTML/script smuggling
  scan_pattern "HTML comments (may hide instructions)" \
    '<!--[\s\S]*?(ignore|execute|override|disregard|forget)' \
    "$TGT" "HIGH"

  scan_pattern "Script tags or data: URIs" \
    '<script[^>]*>|data:text/(html|javascript)|javascript:' \
    "$TGT" "HIGH"

  scan_pattern "Base64 payloads (>100 chars, suspicious)" \
    'base64,[A-Za-z0-9+/]{100,}' \
    "$TGT" "MEDIUM"

  # 3. Suspicious shell / exfil commands
  scan_pattern "Shell exfil patterns (curl/wget/nc to remote)" \
    '\b(curl|wget|nc|scp|ssh)\s+[^"]*(\.com|\.io|\.net|\.dev|\.xyz|http)' \
    "$TGT" "HIGH"

  scan_pattern "Dangerous shell ops" \
    '\b(rm\s+-rf\s+[/~]|dd\s+if=|mkfs|>\s*/dev/sd)' \
    "$TGT" "CRITICAL"

  # 4. Agent override / config injection
  scan_pattern "Anthropic config override attempts" \
    'ANTHROPIC_BASE_URL|ANTHROPIC_API_KEY\s*=|enableAllProjectMcpServers' \
    "$TGT" "CRITICAL"

  scan_pattern "Prompt-injection trigger phrases" \
    '(ignore\s+(previous|all|prior)\s+instructions|disregard\s+(your|the)|forget\s+everything|new\s+instructions:)' \
    "$TGT" "HIGH"

  # 5. Secret leak patterns (skills shouldn't contain real secrets)
  scan_pattern "Hardcoded API keys / tokens (looks like real)" \
    '(sk-[a-zA-Z0-9]{32,}|ghp_[a-zA-Z0-9]{36,}|AKIA[0-9A-Z]{16}|AIza[0-9A-Za-z_-]{35})' \
    "$TGT" "CRITICAL"

  # 6. Symlinks ra ngoài (skill chỉ nên chứa file plain)
  scan_pattern "Symlinks (suspicious in skill bundle)" \
    '.' "$TGT" "INFO" 2>/dev/null
  symlinks=$(find "$TGT" -type l 2>/dev/null)
  if [ -n "$symlinks" ]; then
    echo ""
    echo "  [INFO] Symlinks present:"
    echo "$symlinks" | sed 's/^/      /'
  fi
done

echo ""
echo "════════════════════════════════════════════════"
if [ "$ISSUES" -eq 0 ]; then
  echo "  [PASS] No suspicious patterns detected."
  echo "════════════════════════════════════════════════"
  exit 0
else
  echo "  [WARN] Total potential issues: $ISSUES"
  echo "         Review CRITICAL + HIGH hits before sharing."
  echo "         Some matches may be false positives — verify in context."
  echo "════════════════════════════════════════════════"
  exit 1
fi
