#!/usr/bin/env -S nu --stdin
# Deny `git checkout`, and branch creation that would track an existing remote branch:
# a start point with a slash (remote-tracking ref like origin/main) or --track/-t,
# unless --no-track is given. Covers switch -c/-C, branch, and worktree add -b/-B.
use lib.nu *

const GIT_OPTS_WITH_ARG = ['-C' '-c' '--git-dir' '--work-tree' '--namespace']

# {sub, args} for each `git …` invocation in a shell command line.
def git-subcommands []: string -> list<record> {
  shell-segments | each {|words|
    let words = $words | strip-env
    if ($words | is-empty) or ($words.0 | path basename) != 'git' { return null }
    mut i = 1
    while $i < ($words | length) and ($words | get $i | str starts-with '-') {
      $i += if ($words | get $i) in $GIT_OPTS_WITH_ARG { 2 } else { 1 }
    }
    if $i < ($words | length) { {sub: ($words | get $i), args: ($words | skip ($i + 1))} }
  } | compact
}

def check-tracking [args: list<string>, positionals: list<string>, what: string] {
  if '--no-track' in $args { return }
  if ($args | any {|a| $a in ['-t' '--track'] or ($a | str starts-with '--track=') }) {
    deny $'($what): --track would make the new branch track an existing remote branch. Use --no-track.'
  }
  if ($positionals | is-not-empty) and ($positionals | last | str contains '/') {
    deny ($'($what): start point `($positionals | last)` looks like a remote branch, so the new branch would track it. '
      + 'Add --no-track and set an upstream later via `git push -u origin <name>`.')
  }
}

def main [] {
  for g in ($in | bash-command | git-subcommands) {
    let args = $g.args
    let positionals = $args | where {|a| not ($a | str starts-with '-') }
    match $g.sub {
      'checkout' => { deny '`git checkout` is banned. Use `git switch` (branches) or `git restore` (files).' }
      'switch' => {
        let attached = $args | any {|a| ($a | str starts-with '--create=') or ($a | str starts-with '--force-create=') }
        if $attached or ($args | any {|a| $a in ['-c' '-C' '--create' '--force-create'] }) {
          # positionals: [new-branch, start-point?], unless the name is attached as --create=<name>
          check-tracking $args ($positionals | skip (if $attached { 0 } else { 1 })) 'git switch -c'
        }
      }
      'branch' => {
        # plain creation: git branch [-f] [--track] <name> [<start>]
        if not ($args | any {|a| ($a | str starts-with '-') and $a not-in ['-f' '--force' '-t' '--track' '--no-track'] }) {
          check-tracking $args ($positionals | skip 1) 'git branch'
        }
      }
      'worktree' => {
        # git worktree add -b <name> <path> [<start>]: positionals after "add" are name, path, start
        if ($positionals | first 1) == ['add'] and ($args | any {|a| $a in ['-b' '-B'] }) {
          check-tracking $args ($positionals | skip 3) 'git worktree add -b'
        }
      }
    }
  }
}
