# .claude — Superpowers ⊕ ECC bundle

Bundle `.claude` đã cài sẵn cho Claude Code. Hợp nhất:

- **[Superpowers](https://github.com/obra/superpowers)** — workflow methodology (brainstorming → plan → TDD → review → finish)
- **[Everything-Claude-Code (ECC)](https://github.com/affaan-m/everything-claude-code)** — skill / agent / command / rule chuyên môn
- **`ck` (Context Keeper)** — per-project session memory
- **`continuous-learning-v2`** — instinct-based learning từ tool use

Có thể dùng project-level (`<project>/.claude/`) hoặc global (`~/.claude/`).

## Inventory

| Layer | Count | Vị trí |
|---|---|---|
| Skills | 47 | `skills/<name>/SKILL.md` |
| Agents | 24 | `agents/*.md` |
| Commands | 32 (25 root + 7 `/ck:*`) | `commands/` |
| Rules — common | 10 | `rules/common/*.md` |
| Rules — per-language | java / python / typescript / web | `rules/<lang>/*.md` |
| Hooks | 5 event | `hooks/` + wiring trong `settings.json` |
| Contexts | 3 (dev / review / research) | `contexts/*.md` |
| MCP templates | 27 server reference (chưa activate) | `mcp-configs/` |

## Prerequisites

| Tool | Bắt buộc? | Phục vụ |
|---|---|---|
| **Node.js** ≥ 18 | có (cho ck) | `skills/ck/commands/*.mjs` + SessionStart hook |
| **Python 3** | có (cho cl-v2) | `skills/continuous-learning-v2/scripts/` + observe.sh |
| **Bash** trên PATH | có | Hook polyglot — Git for Windows / WSL trên Windows |
| **prettier** | optional | PostToolUse auto-format JS/TS |
| **ripgrep** (`rg`) | optional | `scripts/sanitize-skill.sh` |

## Verify

```bash
bash scripts/verify.sh
```

Acceptance test — mở fresh session, gõ:

```
Let's make a react todo list
```

→ Claude phải invoke `Skill(using-superpowers)` đầu tiên (auto từ SessionStart hook), sau đó `Skill(brainstorming)` Socratic ONE-AT-A-TIME. **Không** scaffold code trước khi user duyệt design.

## Skills inventory (47)

### Core workflow (13) — Superpowers methodology

`using-superpowers` (auto-prime mỗi session) · `brainstorming` · `writing-plans` · `executing-plans` · `subagent-driven-development` · `dispatching-parallel-agents` · `test-driven-development` · `systematic-debugging` · `verification-before-completion` · `requesting-code-review` · `receiving-code-review` · `finishing-a-development-branch` · `writing-skills`

### Memory & learning (2)

`ck` (per-project session memory) · `continuous-learning-v2` (instinct learning)

### Engineering practices (6)

`coding-standards` · `api-design` · `error-handling` · `codebase-onboarding` · `documentation-lookup` · `e2e-testing`

### AI / LLM app development (5)

`prompt-optimizer` (analyze + tối ưu prompt) · `eval-harness` (pass@k / pass^k eval framework cho RAG + LangChain) · `ai-regression-testing` (catch AI blind spots, sandbox API testing) · `agentic-engineering` (eval-first execution, cost-aware model routing) · `regex-vs-llm-structured-text` (regex vs LLM parsing decision — RAG document parsing)

### Web / TypeScript (7)

`frontend-patterns` · `vite-patterns` · `frontend-design-direction` · `design-system` · `accessibility` · `ui-demo` · `browser-qa`

### Backend (2)

`backend-patterns` · `docker-patterns`

### Python (3)

`python-patterns` · `python-testing` · `fastapi-patterns`

### Java / Spring Boot (6)

`springboot-patterns` · `springboot-tdd` · `springboot-security` · `springboot-verification` · `java-coding-standards` · `jpa-patterns`

### Database (3)

`database-migrations` · `postgres-patterns` · `redis-patterns`

## Layout

```
.claude/
├── CLAUDE.md                       # Slim entry — workflow primer + trỏ rules/
├── README.md                       # File này
├── settings.json                   # Hooks + permissions + env (project source of truth)
├── settings.local.json             # Per-machine overrides
│
├── rules/                          # Layered: common + per-language (lazy-load)
│   ├── common/                     # security · testing · git · agents · hooks · performance · patterns · code-review · coding-style · development-workflow
│   ├── java/                       # coding-style · hooks · patterns · security · testing
│   ├── python/                     # + fastapi.md
│   ├── typescript/
│   └── web/                        # + design-quality.md · performance.md
│
├── agents/                         # 24 subagent chuyên môn
│
├── skills/                         # 47 skill (lazy-load qua Skill tool)
│
├── commands/                       # 32 slash command
│   ├── 25 root chia 5 nhóm:
│   │   ├─ Planning (3):    plan · plan-prd · feature-dev
│   │   ├─ Review (6):      code-review · python-review · fastapi-review · quality-gate ·
│   │   │                   security-scan · test-coverage
│   │   ├─ Build/fix (2):   build-fix · refactor-clean
│   │   ├─ Git/docs (3):    pr · update-docs · update-codemaps
│   │   ├─ Session (4):     checkpoint · clone · half-clone · cost-report
│   │   ├─ Meta (3):        model-route · skill-create · skill-health
│   │   └─ Learning (4):    instinct-status · evolve · promote · prune
│   └── ck/ (7): init · save · resume · info · list · forget · migrate
│
├── hooks/                          # Hook script files (wired via settings.json)
│   ├── run-hook.cmd                # Polyglot cmd↔bash wrapper
│   ├── session-start/session-start # Auto-inject using-superpowers
│   ├── pre-tool-use/{block-destructive, tmux-reminder}
│   ├── post-tool-use/prettier-format
│   ├── stop/console-log-audit
│   └── memory-persistence/{pre-compact, session-end}
│
├── contexts/                       # 3 system-prompt scenario
│   dev.md · review.md · research.md
│
├── mcp-configs/                    # 27 MCP template (chưa enable)
│   ├── mcp-servers.json
│   └── mcp-servers.starter.json
│
├── projects/                       # ck session memory dumps
│
└── scripts/                        # Utilities
    ├── context-bar.sh              # Status line
    ├── sanitize-skill.sh           # Audit hidden unicode + injection
    ├── verify.sh                   # Health check
    ├── worktree-new.sh             # Git worktree helper
    ├── debug-*.sh                  # Debug utilities
    ├── clone-conversation.sh / half-clone-conversation.sh
    └── legacy/                     # Install scripts (chỉ khi distribute lại)
```

## Memory architecture

Hai cơ chế chuyên dụng, lưu **ngoài** `.claude/` để tránh contamination.

### `ck` — Context Keeper (per-project session memory)

| Command | Purpose |
|---|---|
| `/ck:init` | Register project (auto-detect name / stack / repo) |
| `/ck:save` | Save session state — summary, leftOff, nextSteps, decisions, blockers |
| `/ck:resume [name\|N]` | Full briefing để tiếp tục |
| `/ck:info [name\|N]` | Quick snapshot |
| `/ck:list` | Portfolio view tất cả projects |
| `/ck:forget [name]` | Remove project context |
| `/ck:migrate` | Convert v1 → v2 data |

Storage: `~/.claude/ck/contexts/<project>/context.json`. SessionStart hook auto-inject ~100 token summary + detect unsaved session + git activity since last save.

### `continuous-learning-v2` — instinct-based learning

PreToolUse / PostToolUse observe → tạo atomic instincts confidence 0.3-0.9. Project-scoped (v2.1).

Storage: `${XDG_DATA_HOME:-~/.local/share}/ecc-homunculus/projects/<hash>/`. CLI:

```bash
python3 skills/continuous-learning-v2/scripts/instinct-cli.py status
python3 skills/continuous-learning-v2/scripts/instinct-cli.py evolve
python3 skills/continuous-learning-v2/scripts/instinct-cli.py promote
```

## Workflow methodology (Superpowers)

Mỗi task code đi qua 6 bước:

1. **brainstorming** — Socratic dialogue ONE-AT-A-TIME, save design doc
2. **writing-plans** — chia task 2-5 phút, file paths chính xác, verify steps
3. **subagent-driven-development** *hoặc* **executing-plans** — dispatch fresh subagent per task với two-stage review
4. **test-driven-development** — RED test fail FIRST → GREEN minimal code → REFACTOR
5. **requesting-code-review** — review theo severity, CRITICAL block merge
6. **finishing-a-development-branch** — verify tests, choose merge / PR / keep / discard

Skills tự trigger qua `Skill` tool. SessionStart hook prime `using-superpowers` đảm bảo agent invoke skill TRƯỚC mọi tactical action.

## MCP servers

`mcp-configs/mcp-servers.json` có 27 server reference. **KHÔNG bật hết** — Claude Code khuyến nghị < 10 MCP để giữ context window. Copy chỉ MCP cần vào `~/.claude.json`.

Top 6 đề xuất cho stack Java + Python + TS + Web:

1. `github` — PR / issue ops
2. `context7` — live documentation
3. `sequential-thinking` — chain-of-thought
4. `filesystem` — file ops
5. `playwright` — browser automation
6. `exa-web-search` — research

Đổi placeholder `YOUR_*_HERE` thành env var thực tế trước khi enable.

## Maintenance

```bash
# Scan skill/agent files for hidden unicode + injection patterns
bash scripts/sanitize-skill.sh skills
bash scripts/sanitize-skill.sh agents

# Health check
bash scripts/verify.sh

# Status of learned instincts
python3 skills/continuous-learning-v2/scripts/instinct-cli.py status

# Active ck projects
node skills/ck/commands/list.mjs
```

## Credits

- [Jesse Vincent](https://blog.fsck.com) — Superpowers (workflow methodology)
- [Affaan Mustafa](https://github.com/affaan-m) — ECC (skill / agent / command library)
- [Sreedhar GS](https://github.com/sreedhargs89/context-keeper) — ck (Context Keeper, now bundled in ECC)
