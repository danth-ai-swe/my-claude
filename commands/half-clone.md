---
description: Half-clone — chỉ giữ nửa sau hội thoại (YK pattern)
allowed-tools: Bash
---

Giảm token mạnh khi conversation đã dài. Giữ context mới nhất, bỏ phần đầu (thường là exploration).

```bash
.claude/scripts/half-clone-conversation.sh "$1"
```

Tag `[HALF-CLONE]` để track.
