# CLAUDE.md

Guidance for agents working in `~/.agent/claude-plugins/`. The full layout and the reason for this setup are in `~/.agent/README.md`.

## Facts

- `~/.agent` is a git repo. Shared config lives there, and `~/.claude` links into it.
- This folder holds local Claude Code plugins. They are loaded through `CLAUDE_CODE_PLUGIN_DIRS`, which `~/.zshrc` line 206 sets to `$HOME/.agent/claude-plugins`.
- `~/.claude/CLAUDE.md` links to `~/.agent/AGENT_INSTRUCTIONS/CLAUDE.md`, and `~/.claude/statusline-command.sh` links to `~/.agent/statusline-command.sh`. Do not move or rename those targets without updating the links.
- `subtask-tracker` reads `.todo` from the project root every 2 seconds (`subtask-tracker/hooks/register.tsx`, `clock.every(2000)`). Any change to the `.todo` format must be checked against its parser.

## Rules

- Do not change `~/.zshrc`, the env var, or this folder's layout without asking the user first. Startup files affect every shell.
- Do not symlink a plugin from here into `~/.claude/plugins/` unless the user asks. That changes how it loads.
- Keep the env var as a shell export unless the user decides otherwise. Do not move it into `settings.json` on your own.
- Do not run `git add`, `commit`, `push`, or `reset` in `~/.agent` unless the user asks.
- When the loading method changes, update `~/.agent/README.md` too.

## Writing

- No emojis. No em dashes; use hyphens or commas.
- Mark unverified behavior as unverified.
