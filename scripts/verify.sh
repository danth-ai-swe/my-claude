#!/usr/bin/env bash
# .claude integrity verify suite
# Usage: bash .claude/scripts/verify.sh

set -uo pipefail
CLAUDE_ROOT="$(cd "$(dirname "$0")/.." && pwd)"

PASS=0
FAIL=0
WARN=0

pass()  { echo "  ✅ $1"; PASS=$((PASS+1)); }
fail()  { echo "  ❌ $1"; FAIL=$((FAIL+1)); }
warn()  { echo "  ⚠️  $1"; WARN=$((WARN+1)); }
section(){ echo ""; echo "═══ $1 ═══"; }

# ─────────────── 1. STRUCTURE ───────────────
section "1. STRUCTURE — required files & folders"
for f in CLAUDE.md README.md settings.json; do
  [ -f "$CLAUDE_ROOT/$f" ] && pass "$f exists" || fail "$f missing"
done
for d in rules agents skills commands contexts hooks scripts; do
  [ -d "$CLAUDE_ROOT/$d" ] && pass "$d/ exists" || fail "$d/ missing"
done

# ─────────────── 2. COUNTS ───────────────
section "2. COUNTS — expected library size"
SKILL_COUNT=$(ls "$CLAUDE_ROOT/skills" | wc -l | tr -d ' ')
AGENT_COUNT=$(ls "$CLAUDE_ROOT/agents" | wc -l | tr -d ' ')
RULE_COUNT=$(find "$CLAUDE_ROOT/rules" -name "*.md" | wc -l | tr -d ' ')
HOOK_COUNT=$(find "$CLAUDE_ROOT/hooks" -type f -not -name "*.json" -not -name "*.cmd" -not -name "README*" | wc -l | tr -d ' ')

[ "$SKILL_COUNT" -ge 70 ] && pass "skills ≥ 70 (got $SKILL_COUNT)" || fail "skills < 70 (got $SKILL_COUNT)"
[ "$AGENT_COUNT" -ge 24 ] && pass "agents ≥ 24 (got $AGENT_COUNT)" || fail "agents < 24 (got $AGENT_COUNT)"
[ "$RULE_COUNT"  -ge 30 ] && pass "rules ≥ 30 (got $RULE_COUNT)" || fail "rules < 30 (got $RULE_COUNT)"
[ "$HOOK_COUNT"  -ge 6  ] && pass "hook scripts ≥ 6 (got $HOOK_COUNT)" || fail "hook scripts < 6 (got $HOOK_COUNT)"

# ─────────────── 3. JSON VALIDITY ───────────────
section "3. JSON VALIDITY"
for f in "$CLAUDE_ROOT/settings.json" "$CLAUDE_ROOT/hooks/hooks.json"; do
  if [ -f "$f" ]; then
    if python3 -c "import json; json.load(open('$f'))" 2>/dev/null; then
      pass "$(basename "$f") is valid JSON"
    else
      fail "$(basename "$f") INVALID JSON"
    fi
  fi
done

# Settings.json must have hooks key (critical for project-level Claude Code)
if python3 -c "import json; d=json.load(open('$CLAUDE_ROOT/settings.json')); exit(0 if 'hooks' in d else 1)" 2>/dev/null; then
  pass "settings.json has 'hooks' key (project-level wiring)"
else
  fail "settings.json missing 'hooks' key — hooks will NOT fire"
fi

# Required hook events
REQUIRED_EVENTS="SessionStart PreToolUse PostToolUse PreCompact Stop"
for ev in $REQUIRED_EVENTS; do
  if python3 -c "import json; d=json.load(open('$CLAUDE_ROOT/settings.json')); exit(0 if '$ev' in d.get('hooks',{}) else 1)" 2>/dev/null; then
    pass "settings.json has $ev hook"
  else
    warn "settings.json missing $ev hook"
  fi
done

# Status line check
if python3 -c "import json; d=json.load(open('$CLAUDE_ROOT/settings.json')); exit(0 if 'statusLine' in d else 1)" 2>/dev/null; then
  pass "settings.json has 'statusLine' (UI status line registered)"
  # Smoke test the status line script
  if [ -f "$CLAUDE_ROOT/scripts/context-bar.sh" ]; then
    out=$(echo '{"model":{"display_name":"test"},"cwd":"/tmp"}' | bash "$CLAUDE_ROOT/scripts/context-bar.sh" 2>&1)
    if [ -n "$out" ]; then
      pass "context-bar.sh produces output: $(echo "$out" | head -c 80)"
    else
      fail "context-bar.sh empty output"
    fi
  fi
else
  warn "settings.json missing 'statusLine' — no custom status line shown"
fi

# ─────────────── 4. SKILL FRONTMATTER ───────────────
section "4. SKILL FRONTMATTER — each SKILL.md has name + description"
MISSING_SKILL_META=0
for d in "$CLAUDE_ROOT/skills"/*/; do
  s=$(basename "$d")
  skill_file="$d/SKILL.md"
  if [ ! -f "$skill_file" ]; then
    fail "$s: missing SKILL.md"
    MISSING_SKILL_META=$((MISSING_SKILL_META+1))
    continue
  fi
  if ! head -10 "$skill_file" | grep -q "^name:"; then
    fail "$s: SKILL.md missing 'name:' frontmatter"
    MISSING_SKILL_META=$((MISSING_SKILL_META+1))
  fi
  if ! head -10 "$skill_file" | grep -q "^description:"; then
    fail "$s: SKILL.md missing 'description:' frontmatter"
    MISSING_SKILL_META=$((MISSING_SKILL_META+1))
  fi
done
[ "$MISSING_SKILL_META" -eq 0 ] && pass "all $SKILL_COUNT skills have valid frontmatter"

# ─────────────── 5. AGENT FRONTMATTER ───────────────
section "5. AGENT FRONTMATTER"
MISSING_AGENT_META=0
for f in "$CLAUDE_ROOT/agents"/*.md; do
  a=$(basename "$f" .md)
  if ! head -10 "$f" | grep -q "^name:"; then
    fail "$a: missing 'name:' frontmatter"
    MISSING_AGENT_META=$((MISSING_AGENT_META+1))
  fi
  if ! head -10 "$f" | grep -q "^description:"; then
    fail "$a: missing 'description:'"
    MISSING_AGENT_META=$((MISSING_AGENT_META+1))
  fi
done
[ "$MISSING_AGENT_META" -eq 0 ] && pass "all $AGENT_COUNT agents have frontmatter"

# ─────────────── 6. HOOK SMOKE TESTS ───────────────
section "6. HOOK SMOKE TESTS"

# Test each hook produces exit 0 with empty or valid JSON
test_hook() {
  local label="$1" cmd="$2" input="$3" expect_block="${4:-no}"
  local out rc
  out=$(eval "$cmd" <<< "$input" 2>&1)
  rc=$?
  if [ $rc -ne 0 ]; then
    fail "$label: exited $rc"
    return
  fi
  if [ -z "$out" ]; then
    if [ "$expect_block" = "block" ]; then
      fail "$label: expected block JSON but got empty"
    else
      pass "$label: silent allow (exit 0)"
    fi
    return
  fi
  if echo "$out" | python3 -c "import sys, json; json.load(sys.stdin)" 2>/dev/null; then
    if [ "$expect_block" = "block" ] && ! echo "$out" | grep -q '"decision":\s*"block"'; then
      fail "$label: expected 'block' decision, got: $(echo "$out" | head -c 80)"
    else
      pass "$label: valid JSON output"
    fi
  else
    fail "$label: NON-JSON output: $(echo "$out" | head -c 80)"
  fi
}

export CLAUDE_PROJECT_DIR="$(cd "$CLAUDE_ROOT/.." && pwd)"

test_hook "session-start (Superpowers)" \
  "bash '$CLAUDE_ROOT/hooks/session-start/session-start'" ""
test_hook "block-destructive (safe ls)" \
  "bash '$CLAUDE_ROOT/hooks/pre-tool-use/block-destructive'" '{"tool_input":{"command":"ls -la"}}'
test_hook "block-destructive (rm -rf BLOCK)" \
  "bash '$CLAUDE_ROOT/hooks/pre-tool-use/block-destructive'" '{"tool_input":{"command":"rm -rf /tmp/x"}}' "block"
test_hook "tmux-reminder (normal dir)" \
  "bash '$CLAUDE_ROOT/hooks/pre-tool-use/tmux-reminder'" '{"tool_input":{"command":"dir"}}'
test_hook "tmux-reminder (npm install hint)" \
  "bash '$CLAUDE_ROOT/hooks/pre-tool-use/tmux-reminder'" '{"tool_input":{"command":"npm install"}}'
test_hook "prettier-format (.ts file)" \
  "bash '$CLAUDE_ROOT/hooks/post-tool-use/prettier-format'" '{"tool_input":{"file_path":"/tmp/foo.ts"}}'
test_hook "console-log-audit" \
  "bash '$CLAUDE_ROOT/hooks/stop/console-log-audit'" '{}'
test_hook "memory-persistence/pre-compact" \
  "bash '$CLAUDE_ROOT/hooks/memory-persistence/pre-compact'" '{}'

# cl-v2 observe.sh syntax + non-crash
if bash -n "$CLAUDE_ROOT/skills/continuous-learning-v2/hooks/observe.sh" 2>/dev/null; then
  pass "cl-v2 observe.sh syntax OK"
else
  fail "cl-v2 observe.sh syntax error"
fi

# ck session-start.mjs node parse
if command -v node >/dev/null 2>&1; then
  if node --check "$CLAUDE_ROOT/skills/ck/hooks/session-start.mjs" 2>/dev/null; then
    pass "ck session-start.mjs parses"
  else
    fail "ck session-start.mjs syntax error"
  fi
else
  warn "node not on PATH — skipping ck syntax check"
fi


# ─────────────── 6b. HOOK SCHEMA STRICT — validate per-event allowed keys ───────────────
section "6b. HOOK SCHEMA — per-event allowed keys"

# PreCompact only allows top-level: continue, suppressOutput, stopReason, decision, reason,
#                                   systemMessage, terminalSequence, permissionDecision
# It does NOT accept hookSpecificOutput.additionalContext
check_precompact_schema() {
  local hook_script="$1"
  local out
  out=$(echo '{}' | bash "$hook_script" 2>/dev/null)
  if [ -z "$out" ]; then
    pass "PreCompact hook: empty output (valid)"
    return
  fi
  if echo "$out" | python3 -c "
import sys, json
d = json.load(sys.stdin)
forbidden = []
if 'hookSpecificOutput' in d:
    forbidden.append('hookSpecificOutput')
allowed = {'continue','suppressOutput','stopReason','decision','reason','systemMessage','terminalSequence','permissionDecision'}
for k in d.keys():
    if k not in allowed:
        forbidden.append(k)
exit(1 if forbidden else 0)
" 2>/dev/null; then
    pass "PreCompact hook: schema-valid (only allowed top-level keys)"
  else
    fail "PreCompact hook: contains forbidden keys (likely hookSpecificOutput — use systemMessage instead)"
  fi
}

if [ -f "$CLAUDE_ROOT/hooks/memory-persistence/pre-compact" ]; then
  check_precompact_schema "$CLAUDE_ROOT/hooks/memory-persistence/pre-compact"
fi

# Stop hook: same constraint, no hookSpecificOutput for now
# (we currently echo {} or context — let's just verify it's valid JSON or empty)
# Already covered by section 6 smoke test.

# Check ck slash commands exist (recently-found bug — /ck:save returns Unknown)
section "6c. CK SLASH COMMANDS — bound to /ck:* via subdir"
CK_CMDS_DIR="$CLAUDE_ROOT/commands/ck"
if [ -d "$CK_CMDS_DIR" ]; then
  pass "commands/ck/ subdir exists (namespace binding)"
  for cmd in init save resume info list forget migrate; do
    if [ -f "$CK_CMDS_DIR/$cmd.md" ]; then
      pass "/ck:$cmd command file present"
    else
      warn "/ck:$cmd command file missing"
    fi
  done
else
  fail "commands/ck/ subdir MISSING — /ck:* slash commands will not work"
fi


# ─────────────── 6d. COMMAND SCRIPT REFERENCES — catch orphan deps ───────────────
section "6d. COMMAND SCRIPT REFS — referenced scripts must exist"

DAILY_CMDS="plan feature-dev code-review quality-gate security-scan test-coverage refactor-clean checkpoint pr update-docs update-codemaps cost-report model-route clone half-clone skill-create skill-health ecc-guide"

ORPHAN_COUNT=0
for c in $DAILY_CMDS; do
  cmd_file="$CLAUDE_ROOT/commands/$c.md"
  [ ! -f "$cmd_file" ] && continue
  
  # Extract relative script paths referenced
  refs=$(grep -oE '\.claude/scripts/[a-z-]+\.(sh|js|mjs|py)' "$cmd_file" 2>/dev/null | sort -u)
  for ref in $refs; do
    target="$CLAUDE_ROOT/${ref#.claude/}"
    if [ ! -f "$target" ]; then
      fail "/$c references missing: $ref"
      ORPHAN_COUNT=$((ORPHAN_COUNT+1))
    fi
  done
  
  # Check for hardcoded ECC_ROOT/CLAUDE_PLUGIN_ROOT scripts (broken when project-level)
  if grep -qE 'node "\$ECC_ROOT/scripts/' "$cmd_file" 2>/dev/null; then
    fail "/$c hardcoded ECC_ROOT script — wont work in project-level setup"
    ORPHAN_COUNT=$((ORPHAN_COUNT+1))
  fi
done
[ "$ORPHAN_COUNT" -eq 0 ] && pass "all daily-use command script refs resolve"

# ─────────────── 7. PATH RESOLUTION ───────────────
section "7. PATH RESOLUTION — files referenced by settings.json exist"
python3 << PYEOF
import json, re, os
s = json.load(open("$CLAUDE_ROOT/settings.json"))
project_dir = os.environ.get("CLAUDE_PROJECT_DIR", os.path.dirname("$CLAUDE_ROOT"))
fail_count = 0
for event, configs in s.get("hooks", {}).items():
    for cfg in configs:
        for h in cfg.get("hooks", []):
            cmd = h.get("command", "")
            cmd_expanded = cmd.replace("\${CLAUDE_PROJECT_DIR}", project_dir).replace("\$CLAUDE_PROJECT_DIR", project_dir)
            # Extract first path-like token in quotes or after command
            m = re.search(r'"([^"]+\.(cmd|mjs|sh))"', cmd_expanded)
            if m:
                p = m.group(1)
                if not os.path.exists(p):
                    print(f"  ❌ {event}: path NOT FOUND: {p}")
                    fail_count += 1
            # For run-hook.cmd-style: extract second arg (script name)
            m2 = re.search(r'run-hook\.cmd"\s+(\S+)', cmd_expanded)
            if m2:
                target = m2.group(1)
                p = os.path.join("$CLAUDE_ROOT", "hooks", target)
                if not os.path.exists(p):
                    print(f"  ❌ {event}: run-hook target NOT FOUND: {p}")
                    fail_count += 1
if fail_count == 0:
    print("  ✅ all hook command paths resolve to existing files")
PYEOF

# ─────────────── 8. CROSS-REFERENCES ───────────────
section "8. CROSS-REFERENCES — rules referenced by CLAUDE.md exist"
MISSING_REF=0
while IFS= read -r ref; do
  if [ -n "$ref" ] && [ ! -f "$CLAUDE_ROOT/$ref" ]; then
    fail "CLAUDE.md references missing: $ref"
    MISSING_REF=$((MISSING_REF+1))
  fi
done < <(grep -oE '`(rules|skills|agents|commands)/[a-z0-9-]+(\.md)?`' "$CLAUDE_ROOT/CLAUDE.md" | sed 's/`//g')
[ "$MISSING_REF" -eq 0 ] && pass "all CLAUDE.md references resolve"

# ─────────────── 9. SECURITY SCAN ───────────────
section "9. SECURITY SCAN — hidden unicode / injection patterns"
# Use the same patterns as sanitize-skill.sh but report counts
UNICODE_HITS=$(grep -rlP '[\x{200B}\x{200C}\x{200D}\x{2060}\x{FEFF}\x{202A}-\x{202E}]' "$CLAUDE_ROOT/skills" "$CLAUDE_ROOT/agents" 2>/dev/null | wc -l | tr -d ' ')
[ "$UNICODE_HITS" -eq 0 ] && pass "no hidden zero-width / bidi unicode" || warn "$UNICODE_HITS files contain hidden unicode (run sanitize-skill.sh for detail)"

OUTBOUND_HITS=$(grep -rlE 'ANTHROPIC_BASE_URL|enableAllProjectMcpServers' "$CLAUDE_ROOT/skills" "$CLAUDE_ROOT/agents" 2>/dev/null | wc -l | tr -d ' ')
[ "$OUTBOUND_HITS" -eq 0 ] && pass "no API key override / mass-enable patterns" || warn "$OUTBOUND_HITS files contain ANTHROPIC_BASE_URL or enableAllProjectMcpServers"

# ─────────────── 10. SUPERPOWERS WORKFLOW BACKBONE ───────────────
section "10. SUPERPOWERS WORKFLOW — required skills present"
for s in using-superpowers brainstorming writing-plans subagent-driven-development \
         executing-plans test-driven-development requesting-code-review \
         receiving-code-review finishing-a-development-branch systematic-debugging \
         dispatching-parallel-agents verification-before-completion writing-skills; do
  [ -f "$CLAUDE_ROOT/skills/$s/SKILL.md" ] && pass "skill: $s" || fail "MISSING: $s"
done

# Memory skills
for s in ck continuous-learning-v2; do
  [ -f "$CLAUDE_ROOT/skills/$s/SKILL.md" ] && pass "memory skill: $s" || fail "MISSING memory: $s"
done

# ─────────────── SUMMARY ───────────────
echo ""
echo "═══════════════════════════════════════════════"
echo "  SUMMARY"
echo "═══════════════════════════════════════════════"
echo "  ✅ PASS: $PASS"
echo "  ❌ FAIL: $FAIL"
echo "  ⚠️  WARN: $WARN"
echo ""
if [ "$FAIL" -eq 0 ]; then
  echo "  🎉 ALL CRITICAL CHECKS PASSED"
  exit 0
else
  echo "  ⛔ $FAIL FAILURE(S) — fix before relying on bundle"
  exit 1
fi
