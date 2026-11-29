setup() {
  export FAKE_HERDR_LOG=$BATS_TEST_TMPDIR/herdr.log
  touch "$FAKE_HERDR_LOG"
  script=$BATS_TEST_DIRNAME/../.claude/scripts/herdr-claude-integration.sh
  export PATH=$BATS_TEST_DIRNAME/fake-herdr:$PATH
}

@test "installs when claude is not installed" {
  export FAKE_HERDR_STATUS="claude: not installed (/x)"
  run "$script"
  [ "$status" -eq 0 ]
  [ "$(cat "$FAKE_HERDR_LOG")" = "install claude" ]
}

@test "installs when claude is outdated" {
  export FAKE_HERDR_STATUS="claude: outdated (v9) (/x)"
  run "$script"
  [ "$status" -eq 0 ]
  [ "$(cat "$FAKE_HERDR_LOG")" = "install claude" ]
}

@test "skips when claude is current" {
  export FAKE_HERDR_STATUS="claude: current (v11) (/x)"
  run "$script"
  [ "$status" -eq 0 ]
  [ ! -s "$FAKE_HERDR_LOG" ]
}

@test "does nothing when herdr is missing" {
  run env PATH="/usr/bin:/bin" "$script"
  [ "$status" -eq 0 ]
  [[ "$output" == *"herdr not installed"* ]]
}
