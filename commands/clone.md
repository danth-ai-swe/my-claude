---
description: Clone full conversation với UUID mới (thử hướng khác mà không mất nhánh gốc)
allowed-tools: Bash
---

Clone session jsonl hiện tại với UUID mới + tag `[CLONED]`.

```bash
.claude/scripts/clone-conversation.sh "$1"
```

Sau đó dùng `claude --resume <UUID-mới>` để fork branch.
