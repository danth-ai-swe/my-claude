# Agent Orchestration

## Available Agents

24 agents in `agents/`. Subagents return only summaries — they do not consume the parent agent's context.

### Planning & architecture

| Agent | Purpose | When to use |
|-------|---------|-------------|
| **planner** | Feature decomposition into 2-5 min tasks with file paths + verify steps | Task ≥ 5 files, complex features |
| **architect** | System design, scalability, technical trade-offs | New features, large refactors |
| **code-architect** | Implementation blueprints anchored to existing patterns | After plan, before TDD |
| **code-explorer** | Trace execution paths, map layers, document dependencies | Unfamiliar codebase, before edits |

### Quality review

| Agent | Purpose |
|-------|---------|
| **code-reviewer** | General quality, security, maintainability — proactive after edits |
| **code-simplifier** | Reduce code while preserving behavior |
| **refactor-cleaner** | Dead code, duplicates, unused exports |
| **performance-optimizer** | Bottlenecks, bundle size, render optimization |
| **silent-failure-hunter** | Swallowed errors, bad fallbacks, missing propagation |
| **comment-analyzer** | Comment accuracy, rot risk |

### Specialised review

| Agent | Purpose |
|-------|---------|
| **security-reviewer** | OWASP Top 10, secrets, injection, SSRF — use Opus for sensitive code |
| **database-reviewer** | SQL, schemas, migrations, query plans (PostgreSQL focus) |
| **python-reviewer** | PEP 8, idioms, types, perf |
| **typescript-reviewer** | Type safety, async correctness, security |
| **java-reviewer** | Spring Boot / Quarkus auto-detected |
| **fastapi-reviewer** | Async, DI, Pydantic, OpenAPI, security |

### Workflow specialists

| Agent | Purpose |
|-------|---------|
| **tdd-guide** | Enforce RED → GREEN → REFACTOR |
| **debugger** | 4-phase systematic debugging for hard bugs / races |
| **e2e-runner** | Generate, maintain, run Playwright/browser E2E |
| **build-error-resolver** | Minimal-diff fixes for failing JS/TS builds + type errors |
| **java-build-resolver** | Same for Maven / Gradle (Spring Boot, Quarkus aware) |
| **doc-updater** | Update READMEs, codemaps, guides |
| **docs-lookup** | Live docs via Context7 MCP |
| **harness-optimizer** | Audit `.claude/` harness for cost, latency, reliability |

## Immediate Agent Usage

No user prompt needed — fire these proactively:

1. Complex feature requests (≥ 5 files) → **planner**
2. Architectural decision → **architect**
3. Bug fix or new feature → **tdd-guide**
4. Code just written / modified → **code-reviewer**
5. Hard bug → **debugger** + **silent-failure-hunter** in parallel
6. Security-sensitive (auth, payment, secrets) → **security-reviewer** (use Opus)

## Parallel Agent Execution

ALWAYS run independent agents in parallel — single message, multiple `Agent` tool uses:

```
GOOD: 3 agents in one message
  1. security-reviewer on auth module
  2. performance-optimizer on cache layer
  3. typescript-reviewer on utilities

BAD: sequential — first 1, then 2, then 3
```

## Multi-Perspective Analysis

For high-stakes problems, split-role review:

- Factual reviewer (claims vs evidence)
- Senior engineer (design trade-offs)
- Security expert (threat model)
- Consistency reviewer (style, conventions)
- Redundancy reviewer (dedup, dead code)

## Notes

- `planner`, `tdd-guide`, `debugger` are Vietnamese-localised wrappers around the corresponding Superpowers skills (`writing-plans`, `test-driven-development`, `systematic-debugging`).
- `docs-lookup` requires Context7 MCP — see `mcp-configs/mcp-servers.json`.
