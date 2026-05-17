# CLAUDE.md

> Companion docs: `README.md` (inventory + verify), `rules/common/*.md` (standards), `rules/<lang>/` (per-language).

## Behavioral guidelines

Reduce common LLM coding mistakes. These bias toward caution over speed — use judgment for trivial tasks.

### 1. Think Before Coding

**Don't assume. Don't hide confusion. Surface tradeoffs.**

Before implementing:

- State your assumptions explicitly. If uncertain, ask.
- If multiple interpretations exist, present them — don't pick silently.
- If a simpler approach exists, say so. Push back when warranted.
- If something is unclear, stop. Name what's confusing. Ask.

### 2. Simplicity First

**Minimum code that solves the problem. Nothing speculative.**

- No features beyond what was asked.
- No abstractions for single-use code.
- No "flexibility" or "configurability" that wasn't requested.
- No error handling for impossible scenarios.
- If you write 200 lines and it could be 50, rewrite it.

Test: "Would a senior engineer say this is overcomplicated?" If yes, simplify.

### 3. Surgical Changes

**Touch only what you must. Clean up only your own mess.**

When editing existing code:

- Don't "improve" adjacent code, comments, or formatting.
- Don't refactor things that aren't broken.
- Match existing style, even if you'd do it differently.
- If you notice unrelated dead code, mention it — don't delete it.

When your changes create orphans:

- Remove imports/variables/functions that YOUR changes made unused.
- Don't remove pre-existing dead code unless asked.

Test: every changed line should trace directly to the user's request.

### 4. Goal-Driven Execution

**Define success criteria. Loop until verified.**

Transform tasks into verifiable goals:

- "Add validation" → "Write tests for invalid inputs, then make them pass"
- "Fix the bug" → "Write a test that reproduces it, then make it pass"
- "Refactor X" → "Ensure tests pass before and after"

For multi-step tasks, state a brief plan:

```
1. [Step] → verify: [check]
2. [Step] → verify: [check]
3. [Step] → verify: [check]
```

Strong success criteria enable independent looping. Weak criteria ("make it work") require constant clarification.

**These guidelines are working when:** fewer unnecessary changes in diffs, fewer rewrites due to overcomplication, and clarifying questions come BEFORE implementation rather than after mistakes.

## Workflow (every code task)

1. **Understand the request** — if ambiguous, ask one question at a time (Socratic). See §1 above.
2. **Plan** — split into 2-5 minute tasks with explicit file paths and verify steps. See §4 above.
3. **TDD** — RED test fails FIRST → GREEN minimal code → REFACTOR. See §2 above.
4. **Review** — severity-tagged (CRITICAL/HIGH/MEDIUM). CRITICAL blocks merge.
5. **Commit + PR** — conventional commits. Draft PR with test plan. See §3 above.

Skills bundled in this `.claude/`. Invoke via the `Skill` tool in order: `using-superpowers` → `brainstorming` → `writing-plans` → `test-driven-development`. For deeper guidance see `rules/common/development-workflow.md`.

## Environment

- Shell: **bash** (Git Bash / WSL on Windows). Do NOT run PowerShell commands in a bash shell. Prefix `powershell -Command "..."` if PowerShell is required.
- Paths: forward-slash in bash (`/d/...`), absolute Windows path in PowerShell (`D:\...`).

## Rules — read just-in-time (not auto-loaded)

- Security → `rules/common/security.md` (CVE, lethal trifecta, least agency)
- Code quality → `rules/common/coding-style.md` + `code-review.md`
- Testing → `rules/common/testing.md` (TDD, pass@k vs pass^k, 80% coverage)
- Performance → `rules/common/performance.md` (90/10 model selection, context budget)
- Git → `rules/common/git-workflow.md` (conventional commits)
- Per-language → `rules/{java,python,typescript,web}/`

## Subagents (24 in `agents/`)

- Multi-file task (≥ 5 files) → `planner` → `architect` → `tdd-guide` → `code-reviewer`
- Hard bug → `debugger` + `silent-failure-hunter`
- Security-sensitive (auth, payment, secrets) → `security-reviewer` (use Opus)
- Per-language review → `python-reviewer`, `typescript-reviewer`, `java-reviewer`, `fastapi-reviewer`, `database-reviewer`

Subagents return only summaries — they do not consume the parent agent's context.

## Context budget rules

1. Count tokens like money — don't stuff everything into CLAUDE.md.
2. Keep < 10 MCPs active. Lazy-load via `ENABLE_TOOL_SEARCH=true`.
3. Compact at logical boundaries only. Run `/ck:save` before compacting.
4. Verify > trust — test or double-check every output.
5. Hooks are the highest-leverage automation — low setup cost, recurring win.

## Verify

```bash
bash scripts/verify.sh
```

Debug what Claude Code actually reads:

```bash
bash scripts/debug-marker-inject.sh inject rules/common/security.md
# Test prompt that requires reading the rule, then check if Claude quotes the marker
bash scripts/debug-marker-inject.sh restore rules/common/security.md
```
