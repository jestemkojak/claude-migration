# Claude Code migration

Move your Claude Code **config, custom skills, and per-project memories** to a
new computer. By default conversation history is *not* migrated — only the
things that are critical: memories and (via your git repos) docs. Pass
`--with-history` to also carry transcripts so `claude --resume` works.

## What gets migrated

| Item | Source | Why |
|------|--------|-----|
| Global settings | `~/.claude/settings.json` | permissions, hooks, env, statusline config |
| Statusline script | `~/.claude/statusline.sh` | custom statusline |
| Global instructions | `~/.claude/CLAUDE.md` | included if non-empty |
| Keybindings | `~/.claude/keybindings.json` | included if present |
| Custom skills | `~/.claude/skills/` | your personal skills |
| Plugin list | `~/.claude/plugins/installed_plugins.json`, `known_marketplaces.json` | so you can reinstall |
| **Memories** | `~/.claude/projects/<path>/memory/` | persistent per-project facts |

## Conversation history (optional)

Off by default. Add `--with-history` to include the transcript `*.jsonl` files
so you can `claude --resume` past conversations on the new machine:

```bash
./bundle.sh --with-history             # -> ~/claude-migrate.tar.gz
./bundle.sh --with-history /tmp/x.tar.gz
```

This bundles the whole `~/.claude/projects/` tree (transcripts + memory), so the
tarball is much larger (~47M here vs ~36K memory-only). `restore.sh` needs no
extra flags — it extracts and remaps whatever is in the tarball. Resume relies
on the same absolute-path rule as memories (see below); after a home change the
remap renames the dirs, but transcripts also store the old cwd internally, so
resume is most reliable when paths are unchanged.

## What is deliberately left out

- **Session transcripts** (`~/.claude/projects/<path>/*.jsonl`) — unless you
  pass `--with-history` (see above).
- **`.credentials.json`** — log in fresh on the new machine instead of copying a
  token.
- **`~/.claude.json`** — mostly per-project session state and machine IDs.
- **Caches / daemon / runtime state** — regenerated automatically.
- **In-repo docs** (`CONTEXT.md`, `docs/adr/`, etc.) — these live inside each
  repo and arrive when you `git clone`, so no special handling is needed.

## How to use

### On the OLD machine

```bash
cd ~/code/claude-migration
./bundle.sh                 # memory only -> ~/claude-migrate.tar.gz
./bundle.sh /tmp/claude.tar.gz          # choose an output path
./bundle.sh --with-history              # also include conversation history
```

Copy the tarball to the new machine (scp, USB, cloud drive — your choice).
Also bring `claude-migration/` itself (or just `restore.sh`).

### On the NEW machine

```bash
# install Claude Code first, then:
cd ~/code/claude-migration
./restore.sh ~/claude-migrate.tar.gz
```

`restore.sh` extracts everything and prints a short checklist (log in, clone
repos, reinstall plugins, re-add MCP servers).

## The one rule that makes memories load

Memories are keyed by each project's **absolute path**, encoded with `/` → `-`:

```
/home/alice/code/myproject   ->   -home-alice-code-myproject
```

- **Same username + same `~/code` layout** → memories auto-load. Nothing to do.
- **Different home/username** → `restore.sh` detects this (via the source HOME
  recorded at bundle time) and offers to remap the home portion of each memory
  dir automatically.
- **Different project subpath** (e.g. `~/projects` instead of `~/code`) → rename
  the affected `~/.claude/projects/<encoded-path>` folders by hand to match the
  new absolute paths.

In-repo docs don't care about paths — they're just files in the repo.

## Verifying it worked

```bash
cd ~/code/<project> && claude
# then ask: "what do you remember about this project?"
```

If it recalls your earlier feedback/facts, the memory migration succeeded.

## Security note

The **scripts** contain no secrets. The **tarball they produce** does — your
memories, `settings.json` (which may include hook commands), and, with
`--with-history`, full conversation transcripts. Treat the bundle as private:
don't commit it and don't share it. `.gitignore` already excludes `*.tar.gz`.
Auth tokens are never bundled — you log in fresh on the new machine.
