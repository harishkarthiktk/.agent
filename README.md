# ~/.agent

Shared, runtime-agnostic config for AI coding CLIs (Claude Code, OpenCode). This folder is a git repo.

## Layout

- `AGENT_INSTRUCTIONS/` - shared rules. `AGENT_INSTRUCTIONS/CLAUDE.md` is linked from `~/.claude/CLAUDE.md`, which imports `agents-common.md` and `claude-specific.md`.
- `statusline-command.sh` - status line script, linked from `~/.claude/statusline-command.sh`.
- `claude-plugins/` - local Claude Code plugins, loaded through `CLAUDE_CODE_PLUGIN_DIRS`. Has its own `CLAUDE.md` with rules for agents.
  - `subtask-tracker/` - live pane that reads `.todo` from the project root and shows task progress.
- `opencode_agents/` - OpenCode agent definitions.
- `skills/`, `agents/`, `bin/`, `own_notes/`, `antipaterns/` - shared assets.

## How the local plugins are loaded

This machine sets the variable in `~/.zshrc` (line 206):

```sh
export CLAUDE_CODE_PLUGIN_DIRS="$HOME/.agent/claude-plugins"
```

Verified: the variable is set in the current shell, and `subtask-tracker` has a manifest at `claude-plugins/subtask-tracker/.claude-plugin/plugin.json`.

Not verified: that Claude Code scans every subfolder of `CLAUDE_CODE_PLUGIN_DIRS` for plugins. The variable name and the setup plan point that way, but the loader was not read. The pane check under Verify is the real test.

The managed plugin folder is `~/.claude/plugins/`, populated by `/plugin install`. The marketplace and cache entries there are what `/plugin` manages.

## Why it is set up this way

- **One home for shared config.** Rules, scripts, and plugins sit in `~/.agent`, which is one git repo reused across runtimes.
- **Local edits need no reinstall.** Changes to `subtask-tracker/hooks/register.tsx` are not followed by a reinstall. Whether they apply without a reload was not verified. The setup plan expected a hot reload at end of turn.
- **No symlinks to maintain.** The env var points at the folder directly.

## Trade-offs

- Local plugins probably do not appear in `/plugin` lists, since they are not installed from a marketplace. Not checked.
- The setting depends on `~/.zshrc`. Apps started outside a terminal (desktop app, IDE launched from the Dock) may not inherit it, so the plugin may not load there. Not verified.
- The variable is read at process start. New terminals pick it up. Running sessions need `/reload-plugins` or a restart after a change.

## Alternative

To manage the plugin like the marketplace plugins, symlink it into the managed folder and remove the env var line:

```sh
ln -s ~/.agent/claude-plugins/subtask-tracker ~/.claude/plugins/subtask-tracker
```

This is not applied. It changes startup behavior, so it needs an explicit decision first.

## Verify

```sh
echo "$CLAUDE_CODE_PLUGIN_DIRS"        # expect /Users/harish-5102/.agent/claude-plugins
ls ~/.agent/claude-plugins/subtask-tracker/.claude-plugin/plugin.json
```

Then open a project that has a `.todo` file in Claude Code. The `Tasks (done/total)` pane should appear on the right.

`/reload-plugins` reported 10 plugins, which is the same count as `installed_plugins.json`. That output does not show whether `subtask-tracker` is counted, so use the pane check instead.
