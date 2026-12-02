#!/usr/bin/env -S nu --stdin
# Deny cat/sed only when an argument is a literal existing file path (Read/Edit
# can do that). Stdin, globs, and $()/`` args fall through — no builtin covers those.
use lib.nu *

const MESSAGES = {
  cat: 'Use Read to read files, or Write to create them'
  sed: 'Use Edit for modifications, Read for line ranges'
}

def main [] {
  for words in ($in | bash-command | shell-segments) {
    let words = $words | strip-env
    if ($words | is-empty) { continue }
    let base = $words.0 | path basename
    let msg = $MESSAGES | get -o $base
    if $msg == null { continue }
    for w in ($words | skip 1) {
      if ($w | str starts-with '-') or $w =~ '[*?$`\[]' { continue }  # flags, globs, substitutions
      if ($w | path type) != 'file' { continue }                      # sed scripts, missing paths
      deny $'Do not use `($base)` on the plain path `($w)`. ($msg)'
    }
  }
}
