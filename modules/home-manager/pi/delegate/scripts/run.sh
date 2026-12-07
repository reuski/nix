#!/bin/sh
# $1 run dir, $2 repo, $3 model, $4 thinking, $5 tools, $6 budget. Extra args go to pi.
set -eu
umask 077
run=$1; repo=$2; model=$3; thinking=$4; tools=$5; budget=$6
shift 6
status() { printf '%s\n' "$1" > "$run/status.tmp" && mv "$run/status.tmp" "$run/status"; }
printf '%s\n' "$$" > "$run/wrapper.pid"
printf 'active run=%s\n' "$run"
cd -- "$repo" || { status 1; printf 'done rc=1 run=%s\n' "$run"; exit 1; }
"@timeout@" --kill-after=10s "$budget" \
  pi --print --mode text --no-session --model "$model" --thinking "$thinking" \
  --no-extensions --no-mcp --no-skills --no-prompt-templates --no-approve \
  --tools "$tools" \
  --append-system-prompt 'Delegated child: never delegate. Follow the handoff and repository rules. Stay in scope. Report evidence, edits, checks, and blockers. Return approval requests to the lead.' \
  "$@" < "$run/handoff.md" > "$run/answer.md" 2> "$run/stderr" &
child=$!
# GNU timeout's PID is also its managed PGID; never use --foreground.
if ! printf '%s\n' "$child" > "$run/child.pid"; then
  kill -TERM "$child" 2>/dev/null || :
  wait "$child" || :
  status 1; exit 1
fi
rc=0
wait "$child" || rc=$?
if [ "$rc" -eq 0 ] && [ ! -s "$run/answer.md" ]; then rc=1; fi
status "$rc"
printf 'done rc=%s run=%s\n' "$rc" "$run"
exit "$rc"
