# Global instructions

## Dotfiles

The source of truth for this file, `~/.claude/settings.json`, `~/.claude/hooks/`, `~/.zshenv` and the git config (`~/.config/git/config`) is the dotfiles repo at `~/.config/dotfiles` (toml-bombadil; `claude/`, `gitconfig`).
The paths above are symlinks into its rendered, untracked `.dots/` copy, which `bombadil link` overwrites: edit the files in the repo, then run `bombadil link -p macos` (or `-p linux`).
Without `-p` it deletes the profile-specific links.

## Memory

Project memory (`~/.claude/projects/*/memory/`) is only for things specific to that project.
Lessons about tooling or languages used across projects (git, GitHub, Python, hatch, the shell, …) go in this file (in the dotfiles repo, see above): almost all my work is Python or Rust on GitHub.

## Shell

Don’t prefix commands with `cd <dir>;` when the shell is already in that directory.
It keeps its directory between calls, so the `cd` is just noise.

## Git branches

“This PR”/“this branch” means what’s checked out *now*: ask `gh pr view` / `git branch --show-current`.
The git status injected at session start is a stale snapshot; don’t guess from it or from `gh pr list`.

Don’t commit or push: leave changes in the working tree, I commit myself.

Never run `git checkout` yourself (`gh pr checkout` etc. are fine): use `git switch` (`-c` to create) and `git restore`.

A branch’s upstream must be where a `git push` should go:

- Existing PR: the PR’s head branch, in whatever repo it comes from.
  Use `gh pr checkout <n>`.
- New work: no upstream (the push then creates a new branch on the default remote).
  Never `main`, a release/backport branch, or anything else that already exists.
  Careful: branching off a remote-tracking ref (`git switch -c <name> origin/main`) silently makes it the upstream, and with `push.default=upstream` a `git push` then lands on `main`.
  Branch off the local branch (`git switch -c <name> main`) or pass `--no-track`.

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
- **GPU (cupy)**: the Linux machine has an AMD GPU (Radeon RX 6800, ROCm), no NVIDIA card, so the `cupy-cuda*` wheels fail there.
  Install cupy’s ROCm wheel into the project’s env instead: `uv pip install --python "$(hatch env find <env>)/bin/python" cupy-rocm-7-0`.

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
