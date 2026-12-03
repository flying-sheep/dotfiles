#!/usr/bin/env -S nu --stdin
# Deny direct python/pytest/coverage invocations in hatch- or pixi-managed projects,
# pointing at the manager’s run command instead. Dedicated manifest files (hatch.toml,
# pixi.toml) are managed just by existing; pyproject.toml is shared with other tools,
# so it only counts if it actually declares a tool.hatch.envs / tool.pixi table.
use lib.nu *

const UV_SNIPPET = 'For out-of-project scripts, use `uv run --no-project --with=...`.'

def manager []: nothing -> any {
  let py = try { open pyproject.toml } catch { {} }
  if ('hatch.toml' | path exists) or ($py | get -o tool.hatch.envs) != null {
    'hatch'
  } else if ('pixi.toml' | path exists) or ($py | get -o tool.pixi) != null {
    'pixi'
  }
}

def main [] {
  let cmd = $in | bash-command
  let manager = manager
  if $manager == 'hatch' {
    # `hatch run <env>:pytest` bypasses the hatch-test harness (its config, matrix and plugins).
    # Reading existing coverage data (`coverage report/html/json`) is fine, only `coverage run` isn’t.
    if $cmd =~ 'hatch run [^ ]*:(pytest|coverage run)(\s|$)' {
      deny 'Don’t run tests via `hatch run <env>:pytest` or `<env>:coverage run`. Use `hatch test` (select matrix environments with `-i <variable>=<value>`, using a variable from the project’s `hatch-test` matrix config; pass pytest args after `--`, add `--cover` for coverage).'
    }
    # `hatch test` eats its own flags: pytest args must come after `--`.
    # Only look at the `hatch test` command’s own words, not e.g. a piped `grep -v`.
    for words in ($cmd | shell-segments | each { strip-env }) {
      if ($words | first 2) != [hatch test] { continue }
      let own = $words | skip 2 | take while {|w| $w != '--' }
      if ($own | any {|w| $w =~ '^-(p|s|k|x|q|v|n)$' }) {
        deny '`hatch test` interprets short flags itself (see `hatch test --help`, e.g. `-p` is parallel). Put pytest arguments after `--`, e.g. `hatch test -- -q -p no:randomly tests/foo.py`.'
      }
    }
  }
  if $manager != null and $cmd =~ '(?m)(^|[;&|]\s*)(python3?|pytest|coverage)(\s|$)' and not ($cmd | str contains $manager) and not ($cmd | str contains '--version') {
    deny ((match $manager {
      'hatch' => 'This project is hatch-managed (hatch.toml, or tool.hatch.envs in pyproject.toml). Use `hatch test` for pytest, or `hatch run <env>:<command>` for anything else, instead of running python/pytest/coverage directly. '
      'pixi' => 'This project is pixi-managed (pixi.toml, or tool.pixi in pyproject.toml). Use `pixi run <command>` instead of running python/pytest/coverage directly. '
    }) + $UV_SNIPPET)
  }
}
