#!/bin/sh
set -eu
umask 077
mode=managed
case "${1-}" in
  --supervised) mode=auto; shift ;;
  --keep-open | --interactive) mode=hold; shift ;;
esac
if [ "$#" -lt 6 ]; then
  printf 'usage: %s [--supervised|--keep-open] <run> <repo> <model> <thinking> <tools> <budget> [pi args...]\n' "$0" >&2
  exit 2
fi
run=$1; repo=$2; model=$3; thinking=$4; tools=$5; budget=$6
shift 6
run=$(cd -- "$run" && pwd -P) || exit 2
# A launch retry must not erase a result or start a second writer.
if [ ! -f "$run/handoff.md" ] || ! (set -C; printf '%s\n' "$$" > "$run/wrapper.pid"); then
  printf 'run.sh: supply a fresh run directory containing handoff.md\n' >&2
  exit 2
fi
status() { printf '%s\n' "$1" > "$run/status.tmp" && mv "$run/status.tmp" "$run/status"; }
printf 'active run=%s\n' "$run"
not_started() { : > "$run/no-task"; printf 'not-started\n' > "$run/child.pid"; status "$1"; exit "$1"; }
cd -- "$repo" || not_started 1
# A manual terminal may have Git redirected at a different checkout.
if [ -f "$run/writer-tree" ]; then
  unset GIT_DIR GIT_WORK_TREE GIT_COMMON_DIR GIT_INDEX_FILE GIT_OBJECT_DIRECTORY
  unset GIT_ALTERNATE_OBJECT_DIRECTORIES GIT_CONFIG GIT_CONFIG_COUNT GIT_CONFIG_PARAMETERS
  unset GIT_CEILING_DIRECTORIES GIT_DISCOVERY_ACROSS_FILESYSTEM GIT_NAMESPACE GIT_PREFIX
  export GIT_CONFIG_NOSYSTEM=1 GIT_CONFIG_GLOBAL=/dev/null GIT_CONFIG_SYSTEM=/dev/null
  IFS= read -r claimed < "$run/writer-tree" || not_started 2
  actual=$(git rev-parse --show-toplevel) && [ "$actual" = "$claimed" ] || not_started 2
fi
# Record the PID before exec so the parent can verify the exact timeout process.
set -- sh -c 'printf "%s\n" "$$" > "$1" || exit 1; shift; exec "$@"' sh "$run/child.pid" \
  "@timeout@" --kill-after=10s "$budget" \
  sh -c '
    run=$2; model=$3; shift 3
    unavailable() { : > "$run/no-task"; exit 69; }
    # Probe here, under the same deadline and in the terminal that will run Pi.
    # CLI --model otherwise permits fuzzy matching and custom-id fallback.
    rows=$(pi --no-extensions --no-mcp --no-approve --no-skills --no-prompt-templates --list-models "$model" </dev/null) || unavailable
    printf "%s\n" "$rows" | awk -v m="$model" '\''$1 "/" $2 == m { found=1 } END { exit !found }'\'' || unavailable
    exec "$@"
  ' sh --delegate-run "$run" "$model" \
  pi --provider "${model%%/*}" --model "${model#*/}" --thinking "$thinking" \
  --no-extensions --no-mcp --no-skills --no-prompt-templates --no-approve \
  --tools "$tools" \
  --append-system-prompt 'Delegated child: never delegate or start background services. Follow the handoff and repository rules. Stay in scope. Report evidence, edits, checks, and blockers. Return approval requests to the lead.' \
  "$@"
rc=0
if [ "$mode" = managed ]; then
  "$@" --print --no-session < "$run/handoff.md" > "$run/answer.pending" 2> "$run/stderr" || rc=$?
else
  if [ ! -t 0 ] || [ ! -t 1 ] || ! set -m; then
    printf 'run.sh: supervised Pi needs a foreground terminal with job control\n' >&2
    not_started 2
  fi
  PI_DELEGATE_MODE=$mode PI_DELEGATE_RUN=$run PI_DELEGATE_BUDGET=$budget PI_DELEGATE_START=$(date +%s) \
    "$@" -e "@handback@" --session-dir "$run" "@$run/handoff.md" || rc=$?
fi
if [ "$rc" -eq 0 ]; then
  if [ -s "$run/answer.pending" ] && grep -q '[^[:space:]]' "$run/answer.pending"; then
    mv "$run/answer.pending" "$run/answer.md" || rc=1
  else
    rc=1
  fi
fi
status "$rc"
printf 'done rc=%s run=%s\n' "$rc" "$run"
exit "$rc"
