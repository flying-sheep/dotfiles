#!/usr/bin/env zsh
# Used only by shells Claude Code spawns (it sets CLAUDECODE=1); a no-op for every other zsh.
# Sourced before Claude's shell snapshot, so options set here apply to every Bash tool call.
[[ -n ${CLAUDECODE-} ]] || return 0

# bash's `set -euo pipefail`
setopt err_exit no_unset pipe_fail
# bash's `shopt -s lastpipe` is already zsh's default (last pipe stage runs in this shell)

# don't let `cmd >a >b` / `< a < b` silently tee/concatenate like only zsh does
setopt no_multios
