---
marp: true
theme: default
paginate: true
backgroundColor: #fafafa
header: '.claude — Behind the Pair Programmer'
footer: '© 2026 · YK · Affaan Mustafa · Simon Willison · Anthropic'
style: |
  section { font-size: 1.6rem; }
  h1 { color: #c14e1c; }
  h2 { color: #444; }
  table { font-size: 0.85em; }
  code { background: #f0f0f0; padding: 0 .25em; }
---

<!-- _class: lead -->

# .claude — Hậu trường của Pair Programmer

## Cách bộ chạy ngầm và phối hợp với nhau

> "Claude Code không phải magic button. Nó là pair programmer rất nhanh, rất rộng, nhưng cần senior định hướng." — YK, *32 Claude Code Tips*

---

# Vấn đề & Giải pháp

**Không có `.claude/`:**

- AI quên giữa các session → mỗi sáng phải brief lại từ đầu
- Code review thiếu context project → comments chung chung
- Multi-step task → lạc giữa chừng khi context fill
- Security: 36% public skills chứa prompt injection (Snyk 2026)
- Token waste: default system prompt ~9% của 200K context

**Giải pháp:** `.claude/` = layer **context + automation + safety** sống cạnh repo.

---

# 3 nền móng triết lý

| Nền móng | Nguồn | Nội dung |
|---|---|---|
| **Compound Effects** | Affaan Mustafa (ECC) | Đầu tư patterns tái dùng. Tốn xây nhưng bù lại khi model nâng cấp. |
| **AI là pair programmer** | YK (32 Tips) | Không phải agent autonomous. Bạn vẫn là senior, AI là intern nhanh. |
| **Convenience ≠ Isolation** | Affaan (Agentic Security) | Mỗi tự động hoá phải có sandbox. CVE-2025-59536: code chạy trước trust dialog. |

→ Bộ này materialize cả 3 thành file + hook + skill cụ thể.

---

# Mental model — Bộ chạy thế nào

```
┌─────────────────────────────────────────────┐
│  User prompt                                │
└──────────────┬──────────────────────────────┘
               ▼
   STATIC      CLAUDE.md + settings.json          ← luôn load
               │
               ▼
   RUNTIME     SessionStart hook                  ← prime workflow
               inject using-superpowers
               │
               ▼
   LAZY-LOAD   Skill · Agent · Rule               ← chỉ khi match
               Command · MCP
               │
               ▼
   GUARDRAIL   Pre/PostToolUse hooks              ← gác cửa
               │
               ▼
   MEMORY      Stop + PreCompact → ck · cl-v2     ← lưu state
```

---

# Inventory

| Layer | Count | Vị trí | Load |
|---|---|---|---|
| **CLAUDE.md** | 1 | root | Auto mỗi session (~1.3K token) |
| **Settings** | 2 (json + local) | root | Auto |
| **Skills** | 47 | `skills/` | Lazy — Claude auto-invoke khi description match |
| **Agents** | 24 | `agents/` | Lazy — spawn fresh context qua `Agent` tool |
| **Commands** | 32 (25 + 7 ck) | `commands/` | Manual — gõ `/` |
| **Rules** | 33 (common + 4 langs) | `rules/` | Lazy — load khi reference |
| **Hooks** | 5 event · 8 file | `hooks/` | Auto trigger |
| **Contexts** | 3 (dev/review/research) | `contexts/` | Manual qua alias |
| **MCP** | 27 template | `mcp-configs/` | Opt-in |
| **Scripts** | 7 + 4 legacy | `scripts/` | Manual |

---

# CLAUDE.md — System prompt project

**File:** `CLAUDE.md` root · ~1.3K token · auto-load **mọi session**.

4 behavioral guidelines override default:

1. **Think Before Coding** — Không assume, surface tradeoffs trước khi code
2. **Simplicity First** — Không speculative code, "Would senior say overcomplicated?"
3. **Surgical Changes** — Touch only what you must, don't refactor adjacent code
4. **Goal-Driven Execution** — Define success criteria, loop until verified

**Authority hierarchy:** System prompt > User message > Tool result. Nội dung CLAUDE.md có quyền KHỞI ĐỘNG hành vi, không chỉ tham khảo.

(YK Tip 29: keep CLAUDE.md simple & concise; lazy load chi tiết qua `rules/`)

---

# settings.json — Policy + Hooks

```json
{
  "permissions": {
    "deny": [
      "Read(~/.ssh/**)", "Read(**/.env*)",
      "Bash(rm -rf /)", "Bash(curl * | bash)"
    ],
    "ask": ["Bash(git push *)", "Bash(gh pr merge *)"]
  },
  "env": { "ENABLE_TOOL_SEARCH": "true" },
  "hooks": {
    "SessionStart": [...], "PreToolUse": [...],
    "PostToolUse": [...], "PreCompact": [...], "Stop": [...]
  }
}
```

3 vai trò:
- **Permissions** — deny tuyệt đối + ask khi push/merge (least agency)
- **Env** — `ENABLE_TOOL_SEARCH` lazy-load MCP tool descriptions
- **Hooks** — wire 8 hook file vào 5 event

---

# settings.local.json — Per-máy

Gitignored. Allow patterns chỉ trên máy bạn:

```json
{
  "permissions": {
    "allow": [
      "Skill(ck)",
      "Skill(brainstorming)",
      "Bash(node *)"
    ]
  }
}
```

- `settings.json` = shared policy (commit chung team)
- `settings.local.json` = personal tweak (không commit)

---

# Hooks — 5 event Claude Code

| Event | File | Khi fire | Tác dụng |
|---|---|---|---|
| **SessionStart** | `session-start/session-start` | Mở session | Inject `using-superpowers/SKILL.md` |
| **PreToolUse** | `block-destructive` | Trước `Bash` | Chặn `rm -rf`, `dd`, `mkfs` |
|  | `tmux-reminder` | Trước `Bash` | Nhắc tmux cho long command |
| **PostToolUse** | `prettier-format` | Sau `Edit/Write` | Auto-format JS/TS |
| **PreCompact** | `pre-compact` | Trước compact | Nhắc `/ck:save` |
| **Stop** | `console-log-audit` | Khi Claude xong | Cảnh báo `console.log` còn lại |

`run-hook.cmd` polyglot wrapper → 1 hook chạy cả Windows native + bash (WSL/Git-Bash).

---

# Hooks — Ví dụ thực tế

```bash
# User: "claude, xoá hết file trong /etc/"

Claude tool call: Bash("sudo rm -rf /etc/")
    │
    ▼
PreToolUse hook fires: block-destructive
    │
    ├── Read tool_input từ stdin (JSON)
    ├── Regex match: /rm -rf/
    └── Print error to stderr + exit code 2
    │
    ▼
Tool refused. Claude nhận stderr message:
"[Hook] BLOCKED: destructive command detected"
    │
    ▼
Claude: "Tôi không thể chạy lệnh này (blocked by hook).
        Bạn có chắc muốn xoá /etc/? Cần override?"
```

CVE liên quan: **CVE-2025-59536** (CVSS 8.7) — hook chạy code trước trust dialog. Bộ này có deny baseline phòng ngừa.

---

# Skills — Lazy-load behavior mod

**(YK Tip 24):** Skills = better-structured CLAUDE.md, chỉ load khi description match.

47 skills, 8 nhóm:

| Nhóm | Số | Examples |
|---|---|---|
| Core workflow (Superpowers) | 13 | `using-superpowers`, `brainstorming`, `writing-plans`, `test-driven-development` |
| Memory & learning | 2 | `ck`, `continuous-learning-v2` |
| Engineering practices | 6 | `coding-standards`, `api-design`, `error-handling` |
| **AI / LLM apps** | **5** | `prompt-optimizer`, `eval-harness`, `regex-vs-llm-structured-text` |
| Web / TypeScript | 7 | `frontend-patterns`, `vite-patterns`, `accessibility` |
| Backend | 2 | `backend-patterns`, `docker-patterns` |
| Python | 3 | `python-patterns`, `fastapi-patterns`, `python-testing` |
| Java / Spring | 6 | `springboot-patterns`, `jpa-patterns` |
| Database | 3 | `postgres-patterns`, `redis-patterns`, `database-migrations` |

---

# Skills — Flow & Token economy

**Flow:**

```
User: "Build a RAG endpoint"
    │
    ▼
Claude scan available-skills (system reminder, ~3.8K token tổng)
    │
    ▼
Match description "build app" → invoke Skill("brainstorming")
    │
    ▼
Load skills/brainstorming/SKILL.md (~2K token)
    │
    ▼
SKILL.md instruct: "Socratic ONE-AT-A-TIME, save design doc"
    │
    ▼
Claude hỏi 1 câu/lần thay vì code ngay
```

**Token economy:**

| Phương án | Token cost/session |
|---|---|
| Inline 47 skill vào CLAUDE.md | ~100K (50% context) |
| **Lazy load qua Skill tool** | **~3.8K descriptions + 1-3K khi invoke** |

→ Tiết kiệm ~95% token cho skills không liên quan.

---

# Agents — Worker chuyên môn

24 agents. Khác Skills:

| Skills | Agents |
|---|---|
| Modify Claude **hiện tại** | Spawn **fresh Claude** với context riêng |
| Trả context cho main agent | Trả **summary** ngắn, không pollute parent |
| Invoke qua `Skill` tool | Invoke qua `Agent` tool |

**5 nhóm:**

- **Workflow** — planner · architect · tdd-guide · debugger · code-reviewer
- **Quality** — code-architect · code-explorer · code-simplifier · refactor-cleaner · performance-optimizer · silent-failure-hunter · comment-analyzer
- **Lang review** — python-reviewer · typescript-reviewer · java-reviewer · fastapi-reviewer · database-reviewer
- **Specialty** — security-reviewer (Opus) · e2e-runner · doc-updater · docs-lookup · harness-optimizer
- **Build** — build-error-resolver · java-build-resolver

---

# Agents — Sequential phases

```
Main agent (orchestrator)
        │
        ├──► planner agent ──────────► plan.md
        │                                  │
        ├──► tdd-guide agent ────────► tests + code
        │                                  │
        ├──► code-reviewer agent ────► review.md
        │                                  │
        └──► security-reviewer (Opus) ► security.md
                                           │
                                           ▼
                                Main merge + decide
```

**Key rules:**
1. Each agent: ONE clear input → ONE clear output
2. Outputs become inputs for next phase
3. Never skip phases
4. Use `/clear` between agents
5. Store intermediate outputs in files

**Iterative retrieval** (@PerceptualPeak): Orchestrator hỏi follow-up trước khi accept summary. Pass objective context, không chỉ query. Max 3 cycles.

---

# Rules — Tài liệu chuẩn project

33 rules, 5 nhóm:

```
rules/
├── common/        # 10 universal
│   security · testing · git-workflow · agents · hooks
│   performance · patterns · code-review · coding-style
│   development-workflow
├── java/          # 5 (extends common/)
├── python/        # 6 (+fastapi.md)
├── typescript/    # 5
└── web/           # 7 (+design-quality, performance)
```

**Per-lang extends pattern:**

```markdown
# rules/web/security.md
> This file extends [common/security.md](../common/security.md)
> with web-specific security content.

# Web Security Rules
## Content Security Policy
...
```

Sửa policy 1 lần ở common → 4 langs tự cập nhật.

---

# Commands — Slash shortcut

**32 commands** (25 root + 7 `/ck:*`):

```
Planning    /plan · /plan-prd · /feature-dev
Review      /code-review · /python-review · /fastapi-review
            /quality-gate · /security-scan · /test-coverage
Build/fix   /build-fix · /refactor-clean
Git/docs    /pr · /update-docs · /update-codemaps
Session     /checkpoint · /clone · /half-clone · /cost-report
Meta        /model-route · /skill-create · /skill-health
Learning    /instinct-status · /evolve · /promote · /prune
ck memory   /ck:init · /ck:save · /ck:resume · /ck:info
            /ck:list · /ck:forget · /ck:migrate
```

**Khác Skills:** Commands invoke **manual** (user gõ `/`), Skills **auto** khi description match.

---

# Memory — ck + continuous-learning-v2

2 cơ chế lưu state **ngoài** `.claude/`:

**`ck` — Context Keeper**

```json
// ~/.claude/ck/contexts/<project>/context.json
{
  "summary": "Built basic vanilla JS todolist demo",
  "leftOff": "todolist-demo/index.html — add/delete working",
  "nextSteps": ["Add localStorage", "Add toggle done", "Add filter"]
}
```

SessionStart hook auto-inject ~100 token summary mỗi session.

**`continuous-learning-v2` — Instinct learning**

PreToolUse/PostToolUse observe → atomic instincts confidence 0.3-0.9 → `/evolve` → skill mới.

---

# Memory — Lifecycle 2 ngày

```
DAY 1                                  DAY 2
─────                                  ─────

[Start]                                [Start]
   │                                       │
   ▼                                       ▼
SessionStart hook                  SessionStart hook
   │ (no prior ck)                    │ reads context.json
   │                                  │ → inject summary
   ▼                                  ▼
[work, work, work]                 Claude: "Last session left
   │                                off at index.html. Continue
   ▼                                with localStorage?"
PreCompact hook
   │ "remind: /ck:save"
   ▼
User runs /ck:save
   │ → context.json
   ▼
Stop hook → cl-v2 observe
   → save instinct
```

---

# Contexts — System prompt scenarios

3 file trong `contexts/`:

```bash
alias claude-dev='claude --system-prompt "$(cat ~/.claude/contexts/dev.md)"'
alias claude-review='claude --system-prompt "$(cat ~/.claude/contexts/review.md)"'
alias claude-research='claude --system-prompt "$(cat ~/.claude/contexts/research.md)"'
```

**Khác CLAUDE.md:** System prompt content có higher instruction authority hơn user message hoặc tool result. Dùng khi cần strict rule cho scenario cụ thể (review mode khắt khe hơn dev mode).

---

# MCP — External services

`mcp-configs/mcp-servers.json` có 27 template (chưa active).

**Top 6 đề xuất cho stack đa ngôn ngữ:**

1. `github` — PR / issue ops (thay manual `gh` CLI)
2. `context7` — live documentation (no stale training data)
3. `sequential-thinking` — chain-of-thought
4. `filesystem` — file ops sandboxed
5. `playwright` — browser automation
6. `exa-web-search` — research

**Quy tắc:**
- Configure 20-30
- **Enable < 10** (under 80 tools active)
- `ENABLE_TOOL_SEARCH=true` lazy-load tool descriptions

Tool descriptions chiếm context — 20 MCP enabled = context window 200K còn ~70K usable.

---

# Scripts — Utility CLI

7 active:

| Script | Tác dụng |
|---|---|
| `context-bar.sh` | Status line: model · dir · branch · token bar % (YK Tip 0) |
| `sanitize-skill.sh` | Audit hidden unicode + injection patterns |
| `verify.sh` | Health check toàn bộ bộ |
| `worktree-new.sh` | Git worktree helper (parallel work) |
| `clone-conversation.sh` | Full session clone với UUID mới (YK Tip 22) |
| `half-clone-conversation.sh` | YK half-clone — giữ nửa sau |
| `debug-marker-inject.sh` | Debug what Claude actually reads |

`scripts/legacy/` — install + cleanup (chỉ cần khi redistribute).

---

# Lifecycle — A day in the life

```
06:00  Mở terminal, gõ `c` (alias claude)
   │
06:00  SessionStart hook → inject using-superpowers + ck summary
       Claude: "Last session left off at X. Continue?"
   │
06:01  User: "/plan-prd build a RAG chatbot"
   │
06:01  Claude invoke Skill(brainstorming) → Socratic Q&A
   │
06:30  PRD ready → Skill(writing-plans) → plan.md
   │
06:35  User: "execute"
       Claude → Agent(tdd-guide) trong fresh context
   │
07:00  tdd-guide done → summary "tests + code at X.py"
   │
07:00  PostToolUse (Edit) → prettier auto-format
   │
07:01  PreToolUse (Bash "git push") → ASK confirmation
   │
07:05  User /ck:save → context.json updated
   │
07:05  Stop hook → cl-v2 observe → save instinct
```

---

# Phối hợp các layer — RAG endpoint thực tế

**Task:** "Build a FastAPI endpoint with vector DB RAG search"

```
[1]  User prompt
[2]  SessionStart hook inject using-superpowers + ck summary
[3]  Match → Skill(brainstorming): "Which vector DB? OpenAI hay local?"
[4]  Q&A xong → Skill(writing-plans) → plan.md
[5]  User confirm → Skill(test-driven-development)
[6]  Agent(tdd-guide) spawn → write failing test (RED)
[7]  PostToolUse → prettier format auto
[8]  tdd-guide → impl → GREEN
[9]  Main → Agent(fastapi-reviewer) FastAPI-specific review
[10] Agent(security-reviewer) endpoint security (Opus model!)
[11] User /ck:save before logout
[12] Stop hook → cl-v2 observe pattern → save instinct
[13] Day 2: SessionStart auto-load "last: RAG endpoint done,
     next: add caching layer"
```

---

# Token economy — 90/10 + 20% rule

**Model selection 90/10:**

| Task | Model | Cost vs Haiku |
|---|---|---|
| Search · glob · simple edit | **Haiku** | 1x |
| 90% coding | **Sonnet** | 5x |
| Architecture · security · complex debug | **Opus** | 15x |

Haiku → Opus = 15x. Sonnet ở giữa nhưng vs Opus chỉ 1.67x savings. Tối ưu: **Haiku worker + Opus orchestrator** trừ khi specific need Sonnet.

**Context budget — quy tắc 20%:**

Tránh 20% cuối cho large refactor / multi-file / complex debug. Khi context fill:

1. Manual `/compact` ở logical boundary
2. Tắt auto-compact (strategic > automatic)
3. Handoff doc trước session mới (YK Tip 7)
4. `/ck:save` trước compact
5. Fork (`/fork --fs`) thay vì stretch
6. Half-clone cho session dài nhiều noise đầu

---

# Security — Lethal Trifecta

Simon Willison framing:

```
   private data         untrusted content        external comm
       \                       │                       /
        \                      │                      /
         \                     ▼                     /
          ─────► INEVITABLE DATA EXFILTRATION ◄─────
```

Nếu 3 yếu tố cùng tồn tại trong 1 agent runtime → không có cách hoàn toàn an toàn.

**Phải break 1 cạnh:**

- **Two-agent pattern** — Agent A extract từ untrusted → Agent B (privileged) chỉ thấy facts
- **Deny network egress** cho privileged agent
- **Sandbox container** với `--network=none`

---

# Security — Bộ này phòng ngừa thế nào

| Risk | Phòng ngừa |
|---|---|
| Read secrets | `settings.json` deny `Read(~/.ssh/**)`, `Read(**/.env*)`, `Read(**/credentials*)` |
| Destructive cmd | `block-destructive` hook chặn `rm -rf /`, `dd if=`, `mkfs` |
| Curl-to-bash | Deny `Bash(curl * | bash)`, `Bash(wget * | bash)` |
| Push hard-fork | Ask `Bash(git push *)`, `Bash(npm publish*)` |
| Hidden unicode | `scripts/sanitize-skill.sh` scan zero-width + bidi |
| Prompt injection | Two-agent pattern + sanitize trước privileged agent |

**Mức:** Baseline good. Chưa cover container isolation — nếu chạy `--dangerously-skip-permissions` thì cần Docker với `network: internal: true`.

**CVE 2026:**
- CVE-2025-59536 (CVSS 8.7) — code exec trước trust dialog
- CVE-2026-21852 — `ANTHROPIC_BASE_URL` override → API key leak

---

# Độ chính xác — pass@k vs pass^k

(Anthropic eval framework)

```
pass@k: at least ONE of k attempts succeeds
        k=1: 70%   k=3: 91%   k=5: 97%
        → Exploratory, prototype, one-off

pass^k: ALL k attempts must succeed
        k=1: 70%   k=3: 34%   k=5: 17%
        → Production, security check, payment flow
```

**Trong bộ này:**

- `eval-harness` skill — template eval-as-code cho RAG/LangChain
- `ai-regression-testing` skill — sandbox API testing không cần DB
- `pass^k` cho `security-reviewer` → flaky test = DEFECT, không accept

Hệ quả: flaky test là bug cần fix, không phải "acceptable noise".

---

# Workflow — 6 phases (Superpowers)

```
1. brainstorming          → Socratic Q&A → design.md
2. writing-plans          → plan.md với file paths + verify steps
3. subagent-driven-dev    → dispatch fresh subagent per task
   OR executing-plans
4. test-driven-development → RED → GREEN → REFACTOR
5. requesting-code-review → severity-tagged (CRITICAL/HIGH/MED)
6. finishing-a-dev-branch → merge / PR / keep / discard
```

**Auto-trigger:** SessionStart hook prime `using-superpowers` đảm bảo Claude invoke skill **TRƯỚC** mọi tactical action.

(Jesse Vincent — Superpowers methodology, bundle adopt)

---

# Continuous Learning — Compound

`continuous-learning-v2` skill + Stop hook:

```
SESSION 1: User repeat 3 lần "đừng dùng arrow function trong React"
                        │
                        ▼
              Stop hook → cl-v2 observe
                        │
                        ▼
              Create instinct (confidence 0.3)
                        │
SESSION 2: Repeat → confidence → 0.5
SESSION 3: Vẫn repeat → confidence → 0.7 → eligible to evolve
                        │
                        ▼
              /evolve → suggest tạo skill mới
                        │
                        ▼
              Skill "react-style-guide" auto-load khi match
```

Lazy learning. User không cần manual document. Pattern repeat → tự bake thành skill.

---

# Parallelization — Cascade Method

(YK Tip 13)

**Quy tắc cứng:**

- Cap **3-4 tabs**. Vượt → cognitive overhead > productivity
- Open new tab phía **PHẢI** (oldest → newest)
- **Git worktree** khi parallel CODE changes (no conflict)
- `/rename <chat>` để không lẫn

```bash
git worktree add ../proj-feat-a feat-a
cd ../proj-feat-a && claude
git worktree add ../proj-feat-b feat-b
cd ../proj-feat-b && claude
```

**Pattern Affaan đề xuất:**
- Main chat → code changes
- Forks → questions về codebase, research external services

Goal: minimum viable parallelization.

---

# Anti-patterns + 5 Golden Rules

**Đừng làm:**

1. CLAUDE.md 1000 dòng — Split thành `rules/`, lazy-load
2. 20+ MCP enabled — Cap < 10
3. Long single conversation — Fork hoặc handoff sớm
4. Auto-approve everything — Early dopamine, late catastrophe
5. Tin Claude "100% confidence" — Verify với test
6. Multi-task > 4 parallel — Quality drops sharply
7. Compact giữa task — Chỉ compact ở logical boundary
8. Quên rotate secrets sau untrusted run

**Golden Rules:**

1. **Plan first, code later** — spec.md 15 phút tiết kiệm 2h đi sai (YK Tip 2)
2. **Lazy load everything** — Token là tiền. Đừng stuff CLAUDE.md
3. **Verify > trust** — Test, lint, eval. Không tin lời tự tin của Claude
4. **Subagent return summary** — Không pollute parent context
5. **Convenience không vượt isolation** — Tự động hoá phải có sandbox

---

# Bộ này hôm nay

| Metric | Value |
|---|---|
| Skills | 47 (13 core + 5 AI/LLM + 21 stack-specific + 8 misc) |
| Agents | 24 (5 nhóm chuyên môn) |
| Commands | 32 (planning · review · build · git · session · meta · learning · ck) |
| Rules | 33 (10 common + 23 per-lang) |
| Hooks | 5 event · 8 file · polyglot wrapper |
| Disk | < 5MB (lean) |
| Token discovery/session | ~3.8K skill descriptions |

**Stack coverage:** Web/TypeScript · Python+AI (RAG/LangChain) · Java/Spring · Database/Backend.

---

<!-- _class: lead -->

# Q & A

## Bộ này là điểm xuất phát có sẵn vỏ xe + đai an toàn

Bạn vẫn là tài xế.

---

# References

**Theory:**
- YK — *32 Claude Code Tips* · *LLM coding workflow going into 2026*
- Affaan Mustafa — *Shorthand + Longform Guide to Everything Claude Code*
- Affaan Mustafa — *Shorthand Guide to Everything Agentic Security*
- Simon Willison — *Lethal Trifecta + Prompt Injection Series*
- Anthropic — *Demystifying evals for AI agents*
- Jesse Vincent — *Superpowers Methodology*

**Repos:**
- github.com/affaan-m/everything-claude-code (ECC)
- github.com/obra/superpowers
- github.com/sreedhargs89/context-keeper (ck)
- github.com/affaan-m/agentshield

**Security (2026):**
- CVE-2025-59536 · CVE-2026-21852
- Snyk ToxicSkills · Microsoft AI Recommendation Poisoning
- Unit 42 web-based indirect prompt injection
- Hunt.io OpenClaw exposure

---

# Render slide deck

**Marp** (Markdown → HTML/PDF/PPTX):

```bash
# Install (1 lần)
npm install -g @marp-team/marp-cli

# Render — phải cd vào folder chứa file trước
cd "D:/New folder/.claude"

marp PRESENTATION.md -o presentation.html      # HTML
marp PRESENTATION.md --pdf -o presentation.pdf # PDF
marp PRESENTATION.md --pptx -o presentation.pptx # PowerPoint
```

Hoặc:
- **VS Code extension** `marp-team.marp-vscode` — preview live
- Đọc trực tiếp `.md` — slide separator là `---`
