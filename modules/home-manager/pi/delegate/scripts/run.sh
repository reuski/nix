#!/bin/sh
set -eu
umask 077
interactive=
if [ "${1-}" = --interactive ]; then interactive=1; shift; fi
if [ "$#" -lt 6 ]; then
  printf 'usage: %s [--interactive] <run> <repo> <model> <thinking> <tools> <budget> [pi args...]\n' "$0" >&2
  exit 2
fi
run=$1; repo=$2; model=$3; thinking=$4; tools=$5; budget=$6
shift 6
status() { printf '%s\n' "$1" > "$run/status.tmp" && mv "$run/status.tmp" "$run/status"; }
if [ -n "$interactive" ] && { [ ! -t 0 ] || [ ! -t 1 ]; }; then
  printf 'run.sh: --interactive needs a TTY on stdin and stdout\n' >&2
  status 2
  exit 2
fi
printf '%s\n' "$$" > "$run/wrapper.pid"
printf 'active run=%s\n' "$run"
cd -- "$repo" || { status 1; printf 'done rc=1 run=%s\n' "$run"; exit 1; }
set -- "@timeout@" --kill-after=10s "$budget" \
  pi --model "$model" --thinking "$thinking" \
  --no-extensions --no-mcp --no-skills --no-prompt-templates --no-approve \
  --tools "$tools" \
  --append-system-prompt 'Delegated child: never delegate. Follow the handoff and repository rules. Stay in scope. Report evidence, edits, checks, and blockers. Return approval requests to the lead.' \
  "$@"
if [ -n "$interactive" ]; then
  printf '%s\n' "$$" > "$run/child.pid"
  exec "$@" --session-dir "$run" "@$run/handoff.md"
elif [ -t 1 ]; then
  set -- "$@" -e "@progress@"
fi
activity() {
  if [ -t 1 ] && [ -n "${REX_BLOCK:-}" ]; then
    printf '\033]7501;state=%s:app=pi\033\\' "$1" || :
  fi
}
"$@" --print --no-session < "$run/handoff.md" > "$run/answer.md" 2> "$run/stderr" &
child=$!
if ! printf '%s\n' "$child" > "$run/child.pid"; then
  kill -TERM "$child" 2>/dev/null || :
  wait "$child" || :
  status 1; exit 1
fi
activity working
rc=0
wait "$child" || rc=$?
if [ "$rc" -eq 0 ] && [ ! -s "$run/answer.md" ]; then rc=1; fi
status "$rc"
if [ "$rc" -eq 0 ]; then activity done; else activity error; fi
printf 'done rc=%s run=%s\n' "$rc" "$run"
exit "$rc"
