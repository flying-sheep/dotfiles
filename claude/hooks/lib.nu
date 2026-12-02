# Shared helpers for the PreToolUse Bash hooks.

# Print a PreToolUse “deny” decision and exit.
export def deny [reason: string] {
  {hookSpecificOutput: {
    hookEventName: PreToolUse
    permissionDecision: deny
    permissionDecisionReason: $reason
  }} | to json -r | print
  exit 0
}

# The Bash command from the hook’s stdin JSON.
export def bash-command []: string -> string {
  from json | get -o tool_input.command | default ''
}

# Strip leading `VAR=value` environment assignments from a word list.
export def strip-env []: list<string> -> list<string> {
  skip while {|w| $w =~ '^[A-Za-z_]\w*=' }
}

# Split a command line into word lists at `;`, `&`, `|` and newlines outside quotes.
# Unbalanced quotes fall back to naive splitting.
export def shell-segments []: string -> list<list<string>> {
  let cmd = $in
  mut segs = []
  mut words = []
  mut word = ''
  mut started = false  # distinguishes an empty quoted word ('') from no word
  mut quote = ''
  mut escape = false
  for c in ($cmd | split chars) {
    if $escape {
      $word += $c; $escape = false
    } else if $quote == "'" {
      if $c == "'" { $quote = '' } else { $word += $c }
    } else if $c == '\' {
      # shortcut: also escapes any char inside double quotes, fine for these guards
      $escape = true; $started = true
    } else if $quote == '"' {
      if $c == '"' { $quote = '' } else { $word += $c }
    } else if $c in ["'" '"'] {
      $quote = $c; $started = true
    } else if $c in [' ' "\t" "\r" ';' '&' '|' "\n"] {
      if $started { $words = $words | append $word }
      $word = ''; $started = false
      if $c in [';' '&' '|' "\n"] and ($words | is-not-empty) {
        $segs = $segs | append [$words]; $words = []
      }
    } else {
      $word += $c; $started = true
    }
  }
  if $quote != '' or $escape {
    return ($cmd | split row -r '&&|\|\||[;|\n]' | each { split row -r '\s+' | compact -e })
  }
  if $started { $words = $words | append $word }
  if ($words | is-not-empty) { $segs = $segs | append [$words] }
  $segs
}
