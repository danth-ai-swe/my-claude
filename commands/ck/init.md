---
description: Register current project with ck (auto-detect name/stack/repo)
---

Run the ck `init` command. Walk up from $PWD to find `.claude/skills/ck/`, fall back to $HOME:

```bash
D="$PWD"; SKILL=""
while [ "$D" != "/" ] && [ -n "$D" ]; do
  [ -f "$D/.claude/skills/ck/commands/init.mjs" ] && SKILL="$D/.claude/skills/ck/commands/init.mjs" && break
  D="$(dirname "$D")"
done
[ -z "$SKILL" ] && [ -f "$HOME/.claude/skills/ck/commands/init.mjs" ] && SKILL="$HOME/.claude/skills/ck/commands/init.mjs"
[ -z "$SKILL" ] && { echo "[X] ck not installed - run scripts/install-skills.sh"; exit 1; }
node "$SKILL" $ARGUMENTS
```

Display the output verbatim. Reference: `skills/ck/SKILL.md`.