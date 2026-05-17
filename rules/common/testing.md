# Testing Requirements

## 1. Minimum Test Coverage: 80%

Test types (ALL required):

1. **Unit tests** — individual functions, utilities, components
2. **Integration tests** — API endpoints, database operations
3. **E2E tests** — critical user flows (framework chosen per language)

## 2. Test-Driven Development (mandatory)

```
RED   → Write test, run it, see it FAIL
GREEN → Write minimal implementation, run test, see it PASS
REFACTOR → Improve while keeping tests green
VERIFY → coverage >= 80%
```

**Không bao giờ** viết implementation trước test. Test-first không phải gợi ý — đó là cách phát hiện missing requirements sớm.

## 3. Verification Patterns (cho AI workflows)

### 3.1 Checkpoint-Based Eval

Tốt cho linear workflows với clear milestones:

```
Checkpoint 1: Setup → verify schema migration
Checkpoint 2: API layer → verify endpoint contracts
Checkpoint 3: UI integration → verify form submit + display
Checkpoint 4: E2E → verify full user flow
```

Quy tắc: KHÔNG đi qua checkpoint với failing tests. Stop, fix, then proceed.

### 3.2 Continuous Evals

Tốt cho long-running sessions (>2 giờ, nhiều file thay đổi):

- Chạy full test suite mỗi N phút (cron) hoặc sau major changes
- Lint + type-check mỗi `Edit|Write` (đã có hook `prettier-format` + có thể thêm `tsc`)
- Báo regression ngay lập tức → Claude tự rollback

## 4. Metrics: pass@k vs pass^k

Khái niệm từ AI eval, nay áp dụng cho test reliability:

| Metric | Định nghĩa | Khi dùng |
|---|---|---|
| **pass@k** | Ít nhất 1 trong k attempts thành công | "Chỉ cần nó hoạt động" — exploratory, prototype, one-off scripts |
| **pass^k** | TẤT CẢ k attempts đều phải thành công | Consistency requirement — production code, payment flow, security check |

Ví dụ:
- Generate code suggestion cho user → pass@5 đủ (1 trong 5 lựa chọn đúng là OK)
- Run security scan trên PR → pass^5 (nếu k=5 lần khác kết quả → flaky → fail)

Hệ quả thực tế: flaky test là **DEFECT**, không phải acceptable noise. Fix nó hoặc xóa.

## 5. Troubleshooting Test Failures

Trình tự khi test fail:

1. Use **tdd-guide** agent
2. Check test isolation (cleanup giữa các test cases)
3. Verify mocks correct (không mock cái cần test)
4. Fix implementation, **không** fix test (trừ khi test sai)
5. Nếu flaky → tách thành issue riêng, KHÔNG @skip

## 6. Test Structure (AAA Pattern)

```typescript
test('calculates similarity correctly', () => {
  // Arrange
  const vector1 = [1, 0, 0]
  const vector2 = [0, 1, 0]

  // Act
  const similarity = calculateCosineSimilarity(vector1, vector2)

  // Assert
  expect(similarity).toBe(0)
})
```

## 7. Test Naming

Descriptive — explain behavior under test:

```typescript
test('returns empty array when no markets match query', () => {})
test('throws error when API key is missing', () => {})
test('falls back to substring search when Redis is unavailable', () => {})
```

Anti-pattern: `test('test1', ...)`, `test('it works', ...)`.

## 8. Agent Support

- **tdd-guide** — use PROACTIVELY for new features, enforces write-tests-first
- **e2e-runner** — critical user flow verification
- **database-reviewer** — query correctness + perf

## 9. Eval-as-Code

Cho AI workflows phức tạp (subagent orchestration, prompt chain), viết eval test riêng:

```typescript
// evals/security-review.eval.ts
describe('security-reviewer agent', () => {
  it('catches SQL injection in 5 sample diffs', async () => {
    const results = await runEval('security-reviewer', sqliSamples)
    expect(results.passRate).toBeGreaterThanOrEqual(0.95) // pass^5 strict
  })
})
```

Skill `eval-harness` (ECC) có template. Dùng cho:
- Skill regression khi update Claude Code version
- Subagent behavior consistency
- Prompt change validation
