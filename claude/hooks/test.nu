#!/usr/bin/env nu
# Self-check for the hooks: `nu test.nu` (from any directory).
use std/assert

const DIR = path self .

def run-hook [hook: string, cmd: string, --cwd: path]: nothing -> string {
  let cwd = $cwd | default $DIR
  cd $cwd
  {tool_input: {command: $cmd}} | to json | ^nu --stdin ($DIR | path join $hook) | str trim
}

def denied [hook: string, cmd: string, --cwd: path]: nothing -> bool {
  (run-hook $hook $cmd --cwd ($cwd | default $DIR)) != ''
}

def main [] {
  use lib.nu shell-segments
  assert equal ('a "b c" | d;e' | shell-segments) [[a 'b c'] [d] [e]]
  assert equal ("echo 'x" | shell-segments) [[echo "'x"]]

  let g = 'git-branch-guard.nu'
  assert (denied $g 'git checkout main')
  assert (denied $g 'cd x && git -C foo checkout main')
  assert (denied $g 'git switch -c foo origin/main')
  assert not (denied $g 'git switch --no-track -c foo origin/main')
  assert not (denied $g 'git switch -c foo')
  assert (denied $g 'git branch foo origin/main')
  assert not (denied $g 'git branch -d foo/bar')
  assert (denied $g 'git worktree add -b foo ../wt origin/main')
  assert not (denied $g 'echo "git checkout"')
  assert ((run-hook $g 'git checkout x' | from json).hookSpecificOutput.permissionDecision == 'deny')

  let t = 'tool-guard.nu'
  assert (denied $t 'cat lib.nu')
  assert (denied $t "FOO=1 cat 'lib.nu'")
  assert (denied $t 'echo hi | sed -n 1p lib.nu')
  assert not (denied $t 'cat *.nu')
  assert not (denied $t 'cat missing.txt')
  assert not (denied $t 'sed s/a/b/')

  let h = 'hatch-pixi-guard.nu'
  let tmp = mktemp -d
  assert not (denied $h 'pytest' --cwd $tmp)
  '[tool.hatch.envs.default]' | save ($tmp | path join pyproject.toml)
  assert (denied $h 'pytest -x' --cwd $tmp)
  assert (denied $h 'cd x; python foo.py' --cwd $tmp)
  assert not (denied $h 'python --version' --cwd $tmp)
  assert (denied $h 'hatch run default:pytest' --cwd $tmp)
  assert (denied $h 'hatch test -k foo' --cwd $tmp)
  assert not (denied $h 'hatch test -- -k foo' --cwd $tmp)
  assert (denied $h 'cd x && FOO=1 hatch test -i py=3 -x' --cwd $tmp)
  assert not (denied $h 'hatch test -i py=3 2>&1 | grep -v foo; prek run | grep -v Skipped' --cwd $tmp)
  assert not (denied $h 'hatch test -i py=3 > log; grep -E "x|y" log' --cwd $tmp)
  rm ($tmp | path join pyproject.toml); touch ($tmp | path join pixi.toml)
  assert (denied $h 'pytest' --cwd $tmp)
  assert not (denied $h 'pixi run pytest' --cwd $tmp)
  rm -r $tmp
  print 'all passed'
}
