# Global instructions

## Dotfiles

The source of truth for this file, `~/.claude/settings.json`, `~/.claude/hooks/`, `~/.zshenv` and the git config (`~/.config/git/config`) is the dotfiles repo at `~/.config/dotfiles` (toml-bombadil; `claude/`, `gitconfig`).
The paths above are symlinks into its rendered, untracked `.dots/` copy, which `bombadil link` overwrites: edit the files in the repo, then run `bombadil link -p macos` (or `-p linux`).
Without `-p` it deletes the profile-specific links.

## Shell

Don’t prefix commands with `cd <dir>;` when the shell is already in that directory.
It keeps its directory between calls, so the `cd` is just noise.

## Git branches

Don’t commit or push: leave changes in the working tree, I commit myself.

Never use `git checkout`: use `git switch` (`-c` to create) and `git restore`.

Never create a branch that tracks an existing remote branch (e.g. `origin/main`): a later `git push` would land commits directly on e.g. a release branch instead of opening a PR.
A new branch must either have no upstream or track a fresh upstream branch of the same name.

- Prefer the **local** branch as start point: `git switch -c backport-foo-on-1.12.x 1.12.x`.
  If it is behind, fast-forward it first (`git fetch origin 1.12.x:1.12.x`).
- Starting from a remote ref: `git switch --no-track -c <name> origin/main` (never without `--no-track`).
- Give it its own upstream only via `git push -u origin <name>`.
  Before pushing a new branch, `git rev-parse --abbrev-ref <branch>@{upstream}` should say “no upstream configured”.

## Python projects

Determine the environment manager first, by the first match:

1. `python-envs.defaultEnvManager` in `.vscode/settings.json`.
2. `tool.hatch.envs.*` / `tool.pixi` in `pyproject.toml`, `envs.*` in `hatch.toml`, or a `pixi.toml`.
   Not `hatch env show`: it lists default envs (`hatch-test.*`, …) in every project.
3. The project’s own runner (justfile, Makefile, …).

With hatch:

- Get env names from `hatch env show --json | jaq keys`; don’t guess.
  Never plain `hatch env show`: it hides the matrix-generated `hatch-test.*` envs.
- Tests: `hatch test` (not `pytest`) if `[tool.hatch.envs.hatch-test]` exists.
  `-i <variable>=<value>` filters by a variable from `[[tool.hatch.envs.hatch-test.matrix]]`; read it first, there is no built-in `version`.
- **Every** pytest flag goes after `--`, because `hatch test` eats short flags itself: `-p` = `--parallel` (NOT pytest’s plugin flag), `-r` = `--randomize`, `-c` = `--cover`, `-i` = `--include`.
  So `hatch test -p no:randomly` means “run in parallel, collect path `no:randomly`”; correct is e.g. `hatch test -i deps=stable -- -p no:randomly`.
  Don’t add `-q` or `-p no:randomly` by reflex: the project’s pytest config sets output, and random test order is deliberate.
- Anything else: `hatch run <env>:<command>`, including scripts from `[tool.hatch.envs.<env>.scripts]` (e.g. `hatch run docs:build`) instead of the underlying tool (`sphinx-build`, …).

Linting / type checking:

- If the repo has a `.pre-commit-config.yaml`, run **`prek`** (drop-in pre-commit replacement): `prek run --all-files`, `prek run <hook-id> --all-files`, or `prek run` (changed files only).
  Never `ruff`, `mypy`, `ty`, `black`, `pre-commit` or `hatch check` directly: prek wraps them, so a direct call uses different config/versions than CI.
- Otherwise with hatch: `hatch check fmt [--fix]`, `hatch check code [--fix]`, `hatch check types`.
- Never a separate copy via `uvx`/`pipx`.

Running Python:

- **In-project code** (scripts that import the project, quick checks against it): the active env (`$VIRTUAL_ENV/bin/python`) or the project’s runner (`hatch run …`, `pixi run …`, …).
- **Isolated reproducers** (a library or snippet independent of the project): `uv run --no-project --with <deps> …`.
- Never plain `uv run` in a project directory: it creates a stray `.venv/`.

## Writing tests

Before adding a new test function, try really hard to find an existing test to extend, merge with, or parametrize (grep the test dir for the error/feature, check parametrized error tables).
Only add a new test when nothing fits.

Before writing a new `def test_…`, say in your reply which existing test you would extend, or which ones you considered and why none fits.
(A hook blocks the first attempt to add each new test function until you have done this.)

## Fixing type errors

“Fix typing” means making the types *correct*, not making the checker quiet.
Find out why the types disagree (our annotations, our code, or an upstream stub/protocol) and fix that, or report it upstream.
Don’t add `Any`, a silencing `cast(...)`, `# type: ignore`, or a dependency pin without asking me first and explaining why there’s no real fix.

## Sphinx docs

Never set `nitpicky = False` or otherwise turn off broken-reference checking, in any project, not even temporarily.
Fix each unresolved reference instead: intersphinx mappings, xref overrides, docstring fixes, or as a last resort a narrow `nitpick_ignore`/`nitpick_ignore_regex` entry for one specific unfixable upstream target.
