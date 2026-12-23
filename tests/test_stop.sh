#!/usr/bin/env bash
set -euo pipefail
ROOT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
S="${ROOT_DIR}/stop.sh"

expect_exit() {
  local want="$1"; shift
  local rc=0
  "$S" "$@" >/dev/null 2>&1 || rc=$?
  [[ "$rc" == "$want" ]] || { echo "FAIL stop.sh $* -> exit $rc (expected $want)" >&2; exit 1; }
}

"$S" --help | grep -q "Usage:"
expect_exit 2 -p
expect_exit 2 --bogus
expect_exit 2 -p 0
expect_exit 2 --port 70000
rc=0
COLAB_BIN="/nonexistent/colab-cli" "$S" --session "ci-isolated-$$" --port 59999 >/dev/null 2>&1 || rc=$?
[[ "$rc" == "1" ]] || { echo "FAIL missing COLAB_BIN -> exit $rc" >&2; exit 1; }

# --tunnel-only: should skip COLAB_BIN requirement and exit 0
"$S" --help | grep -q -- "--tunnel-only"
rc=0
COLAB_BIN="/nonexistent/colab-cli" "$S" --session "ci-tunnel-only-$$" --port 59998 --tunnel-only >/dev/null 2>&1 || rc=$?
[[ "$rc" == "0" ]] || { echo "FAIL --tunnel-only with missing COLAB_BIN -> exit $rc (expected 0)" >&2; exit 1; }

# --tunnel-only with invalid port should still exit 2
expect_exit 2 --tunnel-only -p 0
expect_exit 2 --tunnel-only --port 70000

# --tunnel-only kills dummy tunnel process and removes PID file
sleep 10 &
mock_pid=$!
PID_FILE="/tmp/glm53-colab-ci-stoptest-$$-19100.pid"
echo "$mock_pid" > "$PID_FILE"
rc=0
COLAB_BIN="/nonexistent/colab-cli" "$S" --session "ci-stoptest-$$" --port 19100 --tunnel-only >/dev/null 2>&1 || rc=$?
[[ "$rc" == "0" ]] || { echo "FAIL --tunnel-only kill mock -> exit $rc" >&2; kill "$mock_pid" 2>/dev/null || true; exit 1; }
[[ ! -f "$PID_FILE" ]] || { echo "FAIL PID file not removed" >&2; kill "$mock_pid" 2>/dev/null || true; exit 1; }
# Clean up mock process if still running
kill "$mock_pid" 2>/dev/null || true

# --tunnel-only with non-existent PID file should not error
rc=0
COLAB_BIN="/nonexistent/colab-cli" "$S" --session "ci-no-pid-$$" --port 19101 --tunnel-only >/dev/null 2>&1 || rc=$?
[[ "$rc" == "0" ]] || { echo "FAIL --tunnel-only no PID file -> exit $rc" >&2; exit 1; }

echo "test_stop.sh ok"
