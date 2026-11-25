# claude-statusline

A two-line status line for [Claude Code](https://claude.com/claude-code), made for a light terminal theme: coloured text, no background highlights.

![Two examples of the status line: one with low usage, one with high](preview.png)

```
~/projects/web-app  ⎇ main •  ·  Opus 5.5  ●●●●○ xhigh
╰ $2.10  ·  5h ━━──────  11%  ↻ 4h 50m  ·  7d ━━━━━━╸─  84%  ↻ 3d 13h
```

**Line 1**

- The folder in bold blue. Its parent folders are lighter, and more than two of them fold into `…`.
- The git branch in violet, with an amber `•` when tracked files have uncommitted changes.
- The model in teal, and the effort level as five rose dots and the level's name (`low` to `max`).

**Line 2**

- The session's cost in gold.
- The 5-hour and 7-day usage limits. Each one is a thin gauge with its percentage and the time until it resets, in green until it is 50% used, then amber, then red from 80%.

Any part Claude Code doesn't report is left out; outside a git repository there is no branch.

## Install

It needs `bash`, `jq`, `git` and a terminal with 256 colours.

```sh
gh repo clone kaiwang13/claude-statusline
cp claude-statusline/statusline-command.sh ~/.claude/
```

Then point Claude Code at it in `~/.claude/settings.json`:

```json
{
  "statusLine": {
    "type": "command",
    "command": "bash ~/.claude/statusline-command.sh"
  }
}
```

Running sessions pick up the setting; the status line appears after their next message.

## Changing the colours

The palette is the block under `# ----- palette` near the top of the script: 256-colour numbers, one deep tone per item and a lighter one for what is secondary. The thresholds for the limits are in `cap_colours`.
