---
description: Migrate ck v1 contexts to v2 format
---

Run the ck `migrate` command. Walk up from $PWD to find `.claude/skills/ck/`, fall back to $HOME:

```bash
D="$PWD"; SKILL=""
while [ "$D" != "/" ] && [ -n "$D" ]; do
  [ -f "$D/.claude/skills/ck/commands/migrate.mjs" ] && SKILL="$D/.claude/skills/ck/commands/migrate.mjs" && break
  D="$(dirname "$D")"
done
[ -z "$SKILL" ] && [ -f "$HOME/.claude/skills/ck/commands/migrate.mjs" ] && SKILL="$HOME/.claude/skills/ck/commands/migrate.mjs"
[ -z "$SKILL" ] && { echo "[X] ck not installed - run scripts/install-skills.sh"; exit 1; }
node "$SKILL" $ARGUMENTS
```

Display the output verbatim. Reference: `skills/ck/SKILL.md`.