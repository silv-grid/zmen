#!/usr/bin/env bash
# The single pass/fail command for ZMEN (ELE-30).
#
# Runs, in order: flutter analyze, flutter test, rules tests, integration tests.
# Every step runs even if an earlier one failed, so one run reports everything.
# Rules and integration tests need the Firebase Emulator Suite (auth 9099,
# firestore 8080) and are skipped with a warning when it is not reachable or
# when no such tests exist yet. A skip never counts as a pass, and never fails.
#
# Exit code: 0 when no step FAILED, 1 otherwise.
# Never touches zmen-fc15b: the emulator is probed on localhost only.

set -u

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MOBILE="$ROOT/apps/mobile"
RULES_TESTS="$ROOT/firebase/test"
INTEGRATION_TESTS="$MOBILE/integration_test"
FIRESTORE_PORT=8080
AUTH_PORT=9099
SKIPPED=77 # runner exit code meaning "nothing to run"

NAMES=()
RESULTS=()
NOTES=()

record() { # name result note
  NAMES+=("$1")
  RESULTS+=("$2")
  NOTES+=("$3")
}

# flutter is only on PATH in interactive shells (see CLAUDE.md), so fall back
# to an interactive bash when it is missing.
run_flutter() {
  if command -v flutter >/dev/null 2>&1; then
    (cd "$MOBILE" && flutter "$@")
  else
    bash -ic "cd '$MOBILE' && flutter $*"
  fi
}

run_step() { # name command...
  local name="$1"
  shift
  echo
  echo "=== $name ==="
  "$@"
  local code=$?
  if [ "$code" -eq 0 ]; then
    record "$name" PASS ""
  else
    echo "FAILED: $name"
    record "$name" FAIL "exit code $code"
  fi
}

port_open() { # port, localhost only
  (exec 3<>"/dev/tcp/127.0.0.1/$1") 2>/dev/null
}

emulator_state() { # prints: ok | down | unsafe
  local host="${FIRESTORE_EMULATOR_HOST:-}"
  case "$host" in
    "" | localhost:* | 127.0.0.1:* | "[::1]:"*) ;;
    *)
      echo unsafe
      return
      ;;
  esac
  if port_open "$FIRESTORE_PORT" && port_open "$AUTH_PORT"; then
    echo ok
  else
    echo down
  fi
}

has_tests() { # dir
  [ -d "$1" ] && [ -n "$(find "$1" -type f \( -name '*.dart' -o -name '*.js' -o -name '*.ts' \) 2>/dev/null | head -n 1)" ]
}

emulator_step() { # name, tests dir, runner function
  local name="$1" dir="$2" runner="$3"
  echo
  echo "=== $name ==="
  case "$EMULATOR" in
    unsafe)
      echo "FAILED: FIRESTORE_EMULATOR_HOST is not localhost; refusing to run."
      record "$name" FAIL "FIRESTORE_EMULATOR_HOST is not localhost"
      return
      ;;
    down)
      echo "SKIP: emulator not reachable on localhost:$FIRESTORE_PORT / $AUTH_PORT"
      record "$name" SKIP "emulator not reachable"
      return
      ;;
  esac
  if ! has_tests "$dir"; then
    echo "SKIP: no tests yet in ${dir#"$ROOT"/}"
    record "$name" SKIP "no tests yet"
    return
  fi
  "$runner"
  local code=$?
  if [ "$code" -eq 0 ]; then
    record "$name" PASS ""
  elif [ "$code" -eq "$SKIPPED" ]; then
    record "$name" SKIP "no runner wired"
  else
    echo "FAILED: $name"
    record "$name" FAIL "exit code $code"
  fi
}

# The issue that adds firebase/test/ puts its command in this function.
run_rules_tests() {
  if [ ! -d "$ROOT/firebase/node_modules" ]; then
    bash -ic "cd '$ROOT/firebase' && npm ci" || return 1
  fi
  bash -ic "cd '$ROOT/firebase' && npm test"
}

# The issue that adds integration_test/ puts its command in this function.
run_integration_tests() {
  echo "SKIP: tests exist but no integration-test command is wired into verify.sh yet"
  return "$SKIPPED"
}

run_step "flutter analyze" run_flutter analyze
run_step "flutter test" run_flutter test

EMULATOR="$(emulator_state)"
emulator_step "rules tests" "$RULES_TESTS" run_rules_tests
emulator_step "integration tests" "$INTEGRATION_TESTS" run_integration_tests

echo
echo "=== summary ==="
FAILED=0
for i in "${!NAMES[@]}"; do
  line="$(printf '%-20s %s' "${NAMES[$i]}" "${RESULTS[$i]}")"
  [ -n "${NOTES[$i]}" ] && line="$line (${NOTES[$i]})"
  echo "$line"
  [ "${RESULTS[$i]}" = FAIL ] && FAILED=1
done

if [ "$FAILED" -eq 0 ]; then
  echo "verify: OK (SKIP is a warning, not a pass)"
  exit 0
fi
echo "verify: FAILED"
exit 1
