# Performance Optimization

## 1. Model Selection — quy tắc 90/10

### Phân bố thực tế

- **90% coding tasks** → Sonnet 4.6 (best balance for daily work)
- **10% complex tasks** → upgrade lên Opus khi:
  - Attempt đầu (Sonnet) thất bại
  - Task span ≥ 5 files
  - Architectural decisions
  - Security-critical code
  - Complex multi-step debugging

### Cost analysis: Vì sao Haiku + Opus có thể tiết kiệm hơn Haiku + Sonnet + Opus

| Combo | Price gap | Tiết kiệm thực tế |
|---|---|---|
| Haiku → Sonnet | ~3x | 1.67x so với Opus |
| Sonnet → Opus | ~5x | — |
| Haiku → Opus | ~15x | Skip Sonnet → 1.67x savings không đáng quan tâm với 90% workload chạy Haiku |

**Insight:** Sonnet ở giữa nhưng price differential vs Opus chỉ 1.67x — nếu workflow của bạn đã có Haiku worker + Opus orchestrator, thêm Sonnet ít khi đáng giá. Trừ khi bạn cần coding capability cao hơn Haiku nhưng không cần reasoning depth của Opus → đó là sweet spot duy nhất của Sonnet.

### Bảng quyết định task type

| Task Type | Model | Lý do |
|-----------|-------|-------|
| File search, glob, exploration | **Haiku** | Nhanh, rẻ, đủ dùng |
| Simple edits, clear instructions | **Haiku** | Single-file, ít ambiguity |
| Multi-file implementation | **Sonnet** | Best balance cho coding |
| Architecture decisions | **Opus** | Deep reasoning |
| PR reviews | **Sonnet** | Hiểu context, catch nuance |
| Security analysis | **Opus** | Không miss được vulnerabilities |
| Complex debugging | **Opus** | Cần hold entire system in mind |
| Writing docs | **Haiku** | Cấu trúc đơn giản |
| Lightweight subagent worker | **Haiku** | Frequent invocation, low cost |

### Khi nào downgrade về Haiku

- Task lặp đi lặp lại (>10 lần/giờ)
- Output đã biết format (template-based)
- Subagent worker trong multi-agent system
- File search / grep / glob phase

## 2. Context Window Management

### Quy tắc 20%

Avoid last 20% of context window cho:
- Large-scale refactoring
- Feature implementation spanning multiple files
- Debugging complex interactions

Lower context sensitivity (an toàn ở 80-100%):
- Single-file edits
- Independent utility creation
- Documentation updates
- Simple bug fixes

### "Context như sữa tươi"

Hiệu suất giảm dần khi conversation kéo dài. Chiến lược:

1. **Manual compact** (`/compact`) tại logical boundary (sau milestone, trước phase mới)
2. **Tắt auto-compact** (`/config`) — strategic > automatic
3. **Handoff document** trước session mới: lưu "what worked / what failed / what's left"
4. **`/ck:save`** trước compact để giữ chi tiết
5. **Fork** (`--fork-session`) thay vì tiếp tục session quá dài
6. **Half-clone** cho long sessions có nhiều noise đầu — giữ recent half

## 3. Tool Optimization

### Token-aware tools

- **`mgrep`** (memory-grep) thay cho `grep`/`ripgrep` khi feasible — benchmark cho thấy ~2x ít tokens hơn ở chất lượng tương đương
- **Background processes** qua tmux: process toàn bộ output ngoài context, chỉ feed phần cần thiết
- **`token-optimizer-mcp`** cho content dedup nếu xử lý nhiều text trùng

### Input tokens là cost driver

Opus: $15/M input, $75/M output. Input chiếm ~70% chi phí thực tế.
→ Ưu tiên giảm input (concise CLAUDE.md, lazy-load MCP, modular files) hơn output.

## 4. Extended Thinking + Plan Mode

Extended thinking mặc định ON, reserve 31,999 tokens cho internal reasoning.

Control:
- **Toggle:** Option+T (macOS) / Alt+T (Windows/Linux)
- **Config:** `alwaysThinkingEnabled` trong `~/.claude/settings.json`
- **Budget cap:** `export MAX_THINKING_TOKENS=10000`
- **Verbose:** Ctrl+O xem thinking output

Cho complex tasks:
1. Ensure extended thinking ON (default)
2. Enable Plan Mode cho structured approach
3. Multiple critique rounds cho thorough analysis
4. Split role sub-agents cho diverse perspectives

## 5. Codebase Modularity → Token Cost

File lớn (>800 dòng) → Claude phải đọc nhiều lần, mất context giữa chừng.
File modules nhỏ (200-400 dòng) → ít tool calls, ít token waste, kết quả tốt hơn ngay lần đầu.

**Quy tắc cứng:** file >800 lines = refactor trigger. Bóc utility/component/type ra file riêng.

## 6. Build Troubleshooting

Build fail → KHÔNG retry blindly. Trình tự:

1. Use **build-error-resolver** agent (Haiku đủ — error trace là pattern matching)
2. Analyze error messages từ root → leaf
3. Fix incrementally (1 issue/iteration)
4. Verify sau mỗi fix bằng test cho file đó

## 7. Eval-Driven Optimization

Đo trước khi optimize. Đừng tin assumption.

| Pattern | Khi dùng |
|---|---|
| **Checkpoint-based** | Linear workflow, biết trước milestones. Verify theo criteria, fix trước khi tiếp tục. |
| **Continuous evals** | Long-running session. Chạy mỗi N phút hoặc sau major changes. Báo regression ngay. |

Metrics:
- `pass@k` — ít nhất 1 trong k attempts pass. Dùng khi "chỉ cần nó hoạt động".
- `pass^k` — toàn bộ k attempts phải pass. Dùng khi cần consistency tuyệt đối (production, security).
