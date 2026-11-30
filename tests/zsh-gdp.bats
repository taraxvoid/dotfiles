# gdp from .zsh_aliases, with `gh pending-deploys` stubbed to print $ROWS
setup() {
  command -v zsh >/dev/null || skip "zsh not installed"
}

gd() {
  zsh -fc 'gh() { [[ -n $ROWS ]] && print -r -- "$ROWS"; return 0 }; source "$0"; gdp' \
    "$BATS_TEST_DIRNAME/../.zsh_aliases"
}

@test "gdp says so when nothing is waiting" {
  ROWS= run gd
  [ "$status" -eq 0 ]
  [ "$output" = "No deployments are waiting for review." ]
}

@test "gdp does not claim nothing is waiting when gh fails" {
  run zsh -fc 'gh() { return 1 }; source "$0"; gdp' "$BATS_TEST_DIRNAME/../.zsh_aliases"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}

@test "gdp leaves glob characters in rows alone" {
  ROWS=$'5\t*\tcan-approve' run gd
  [ "$output" = $'5\t*\tcan-approve' ]
}

@test "gdp prints waiting rows as they are" {
  ROWS=$'5\tprod\tcan-approve' run gd
  [ "$output" = $'5\tprod\tcan-approve' ]
}
