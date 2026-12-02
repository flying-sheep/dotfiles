# Global instructions

## Dotfiles

The source of truth for this file, `~/.claude/settings.json`, `~/.claude/hooks/`, `~/.zshenv`
and the git config (`~/.config/git/config`) is the dotfiles repo at `~/.config/dotfiles`
(`claude/`, `gitconfig`). The paths above are symlinks into its rendered `.dots/` copy, which `bombadil link` overwrites:
edit the files in the repo, then run `bombadil link -p linux` (or `macos`).

## Git branches

Never create a branch that tracks an existing remote branch (e.g. `origin/main`).
A new branch must either have no upstream or track a fresh upstream branch of the same name.

- Starting from a remote ref: `git switch --no-track -c <name> origin/main` (never without `--no-track`).
- Give it its own upstream only via `git push -u origin <name>`.

## Python projects

Determine the environment manager first, by the first match:

1. `python-envs.defaultEnvManager` in `.vscode/settings.json`.
2. `tool.hatch.envs.*` / `tool.pixi` in `pyproject.toml`, `envs.*` in `hatch.toml`, or a `pixi.toml`.
   Not `hatch env show`: it lists default envs (`hatch-test.*`, …) in every project.
3. The project's own runner (justfile, Makefile, …).

With hatch:

- Get env names from `hatch env show --json | jaq keys`; don't guess.
- Tests: `hatch test` (not `pytest`) if `[tool.hatch.envs.hatch-test]` exists. `-i <variable>=<value>` filters by a variable
  from `[[tool.hatch.envs.hatch-test.matrix]]`; read it first, there is no built-in `version`.
- Anything else: `hatch run <env>:<command>`, including scripts from `[tool.hatch.envs.<env>.scripts]`
  (e.g. `hatch run docs:build`) instead of the underlying tool (`sphinx-build`, …).
- Format/lint/type-check: `hatch check fmt [--fix]`, `hatch check code [--fix]`, `hatch check types`, even for one-offs;
  never a separate copy via `uvx`/`pipx`.

## Sphinx docs

Never set `nitpicky = False` or otherwise turn off broken-reference checking, in any project, not even temporarily.
Fix each unresolved reference instead: intersphinx mappings, xref overrides, docstring fixes,
or as a last resort a narrow `nitpick_ignore`/`nitpick_ignore_regex` entry for one specific unfixable upstream target.
