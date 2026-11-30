# gdl/gds/gdv from .zsh_aliases, with gh stubbed to filter canned GraphQL JSON
setup() {
  command -v zsh >/dev/null || skip "zsh not installed"
  export JSON='{"data":{"repository":{"deployments":{"nodes":[
    {"databaseId":9,"environment":"prod","ref":{"name":"main"},"commit":{"abbreviatedOid":"abc1234"},"creator":{"login":"me"},"createdAt":"2026-11-29T10:00:00Z","latestStatus":{"state":"IN_PROGRESS"}},
    {"databaseId":8,"environment":"staging","ref":{"name":"main"},"commit":{"abbreviatedOid":"abc1234"},"creator":{"login":"me"},"createdAt":"2026-11-29T09:00:00Z","latestStatus":null},
    {"databaseId":7,"environment":"prod","ref":{"name":"main"},"commit":{"abbreviatedOid":"def5678"},"creator":{"login":"me"},"createdAt":"2026-11-28T09:00:00Z","latestStatus":{"state":"SUCCESS"}}]}}}}'
}

d() {
  zsh -fc 'gh() { local a; for a in "$@"; do [[ $a == .data* ]] && { print -r -- "$JSON" | jq -r "$a"; return; }; done; return 1 }
    source "$0"; '"$1" "$BATS_TEST_DIRNAME/../.zsh_aliases"
}

@test "gdl lists deployments with lowercase state" {
  run d gdl
  [ "$status" -eq 0 ]
  [[ "$output" == *"9"*"prod"*"in_progress"* ]]
  [[ "$output" == *"8"*"staging"*"none"* ]]
  [[ "$output" == *"7"*"prod"*"success"* ]]
}

@test "gds shows only the latest deployment per environment" {
  run d gds
  [ "$status" -eq 0 ]
  [[ "$output" == *"in_progress"* ]]
  [[ "$output" != *"def5678"* ]]
}

@test "gdl does not claim there are none when gh fails" {
  run zsh -fc 'gh() { return 1 }; source "$0"; gdl' "$BATS_TEST_DIRNAME/../.zsh_aliases"
  [ "$status" -eq 1 ]
  [ -z "$output" ]
}

@test "gdv needs an id off a terminal" {
  run d gdv
  [ "$status" -eq 1 ]
}

@test "gdl -l prints the table off a terminal" {
  run d 'gdl -l prod'
  [ "$status" -eq 0 ]
  [[ "$output" == ID*ENV*STATE* ]]
}

@test "gdv with an id prints that deployment's history" {
  run zsh -fc 'gh() { [[ $2 == repos/*/deployments/42/statuses ]] && print -r -- "[{\"created_at\":\"2026-11-29T10:00:00Z\",\"state\":\"success\",\"description\":\"ok\",\"log_url\":\"u\"}]" | jq -r "$4"; }
    source "$0"; gdv 42' "$BATS_TEST_DIRNAME/../.zsh_aliases"
  [ "$status" -eq 0 ]
  [[ "$output" == *"2026-11-29 10:00"*"success"*"ok"* ]]
}
