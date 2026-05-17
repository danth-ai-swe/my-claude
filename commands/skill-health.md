---
description: Audit skill library — find stale, broken, missing description, low-quality skills
allowed-tools: Bash, Read, Glob, Grep
---

**Mục tiêu:** Inline audit `.claude/skills/` để phát hiện skill cần maintenance. Không phụ thuộc external Node script.

## Bước 1 — Inventory

```bash
# Liệt kê toàn bộ skill + size + last modified
cd "${CLAUDE_PROJECT_DIR}/.claude/skills" || cd "$HOME/.claude/skills"
for d in */; do
  s="${d%/}"
  if [ -f "$s/SKILL.md" ]; then
    size=$(wc -l < "$s/SKILL.md")
    modified=$(stat -c "%y" "$s/SKILL.md" 2>/dev/null | cut -d' ' -f1)
    echo "$s|$size|$modified"
  else
    echo "$s|NO-SKILL-MD|-"
  fi
done | sort
```

## Bước 2 — Per-skill health check

Cho mỗi skill, Claude kiểm tra:

1. **SKILL.md exists** + frontmatter parsed correctly
2. **`name:` frontmatter** matches directory name (catch rename inconsistency)
3. **`description:`** không rỗng + dài < 500 ký tự (description quá dài → skill auto-trigger kém)
4. **Description specificity**: có verb hành động + trigger words? Vd: tốt = "Use when creating React components"; tệ = "About React"
5. **Last modified**: > 6 tháng → flag stale (skill có thể outdated)
6. **Body length**: < 20 dòng → quá thin (skill chưa đủ guidance); > 500 dòng → có thể split

## Bước 3 — Report severity

Output Markdown table:

| Skill | Status | Issues | Action |
|-------|--------|--------|--------|
| brainstorming | ✅ healthy | — | — |
| <name> | ⚠️ stale | last modified 8 months | Review + refresh |
| <name> | ❌ broken | description missing | Add description |
| <name> | 🔍 review | body very short (15 lines) | Expand guidance |

## Bước 4 — Recommendations

Sau khi report, suggest 3 actions:
- **Refresh top 3 stale skills** — dispatch agent `doc-updater` for each
- **Fix broken**: open each in editor → add missing field
- **Consider deprecating**: nếu skill chưa được trigger 6+ tháng (check qua continuous-learning-v2 instinct log nếu có)

## Bước 5 — Cross-check với cl-v2 (optional)

```bash
python3 "${CLAUDE_PROJECT_DIR}/.claude/skills/continuous-learning-v2/scripts/instinct-cli.py" status 2>/dev/null \
  || echo "cl-v2 not initialized yet — skipping instinct cross-check"
```

Nếu cl-v2 có data → đối chiếu skill nào được trigger thực tế gần đây vs skill nào không bao giờ.

---

**Lưu ý:** Bản này thay thế `node scripts/skills-health.js` (cần ECC plugin install). Inline LLM analysis có thể chậm hơn 1-2x nhưng không cần dependency.
