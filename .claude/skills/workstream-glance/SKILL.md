---
name: workstream-glance
description: Print the status line's readings into the conversation -- project, branch, workstream, model, context left, smart zone, kit version -- for a view with no status line (claude.ai/code, the Claude app, Remote Control).
disable-model-invocation: true
---

# Workstream Glance

Run this, then reply with its output exactly as printed, inside one fenced code block, and nothing else: no summary, advice or next step.

```sh
sh .claude/scripts/status-line.sh --glance "$PWD" "${CLAUDE_SESSION_ID}" </dev/null
```

The figures come from the status line's own script and its record of this session, so they are what the status line last showed. A `context:` line saying why there is no reading is the answer, not an error to work around.
