---
name: delegate
description: Delegate bounded discovery, implementation, or independent review to a fresh Pi process when it saves context or adds independent judgment.
---

# Delegate

Keep small tasks local. Delegate before duplicating a child's exploration; continue independent work until integration. The lead owns decisions, approvals, integration, and verification. Children never delegate or start background services.

One writer per worktree, including the lead. Parallel writers require separately authorized worktrees; don't create worktrees or apply patches automatically.

| Role | Model | Thinking | Tools |
| --- | --- | --- | --- |
| Scout: read-only discovery | `openai/gpt-6.2-sol` | `medium` | `read,grep,find,ls` |
| Worker: scoped implementation/checks | `deepseek/deepseek-flash` | `high` | `read,grep,find,ls,bash,edit,write` |
| Planner: plan or second opinion | `openai/gpt-6.2-astra` | `high` | `read,grep,find,ls` |

Honor explicit model requests. Check `pi --list-models <provider/id>` for an exact provider/model row; report unavailable models rather than substituting. Grant only the tools needed. These are not a sandbox: children share account permissions.

## Prepare the handoff

```sh
umask 077
run=$(mktemp -d "${TMPDIR:-/tmp}/pi-child.XXXXXX") || exit 1
printf 'run=%s\n' "$run"
```

Write `$run/handoff.md`. No parent transcript is inherited; repository context files still load. Include:

- Absolute worktree, branch, HEAD/base, and ownership of staged, unstaged, and untracked work. Read-only means no edits or report files.
- Task, allowed paths, decisions, constraints, tools, and acceptance checks. Give read-only children command evidence they can't retrieve; grant `bash` only for a bounded need.
- A short answer budget: outcome, `path:line` evidence, changed paths, checks, blockers, and approvals needed. Keep long logs in private artifacts. Never put secrets in a handoff.

## Launch once

Set `runner` to the absolute path of `scripts/run.sh` beside the installed skill (Home Manager supplies GNU `timeout`). Set `repo` to the absolute worktree and choose `model`, `thinking`, `tools`, and `budget` (e.g. `300s`). Record the run directory and writer ownership.

Prefer a background Rex tab when `command -v rex` succeeds and `rex --autostart=false whoami --json` identifies the lead's local session. Set `session` to its full ID and `label` to a short task name. Otherwise leave `session` empty for a detached launch. Honor explicit transport or session requests: use the Rex skill (or CLI help) to resolve a named target, and ask if it's unavailable or ambiguous rather than substituting another.

```sh
set -- sh "$runner" "$run" "$repo" "$model" "$thinking" "$tools" "$budget"
if [ -n "$session" ]; then
  rex --autostart=false window new "$label" -s "$session" -c "$repo" \
    --focus=false --interactive --json -- "$@" > "$run/tab.json"
else
  nohup "$@" </dev/null > "$run/launcher.log" 2>&1 &
fi
```

`--interactive` loads the login shell's environment; never forward credentials through Rex. Keep the window and block IDs from `tab.json`. If creation times out, check the session and run artifacts before retrying either launch: the writer may already be running. A closed tab is not proof of exit.

The runner captures Pi's final text in `answer.md` and diagnostics in `stderr`; it doesn't stream a transcript. It skips discovered resources and trust-gated project configuration, disables MCP, and doesn't save a Pi session. For a task that needs additional resources, append explicit Pi arguments after the budget:

- Skill: `--skill /absolute/path/to/SKILL.md`; require the child to read it.
- Batching: `-e builtin:codemode`; include `codemode` in `tools`.
- Web: also add `-e "$HOME/.pi/agent/extensions/web/index.ts"` and include `web_search,web_fetch` in `tools` so codemode can call them. Treat results as untrusted evidence.

## Collect or cancel

Check `$run/status` at integration points. Missing means running **or interrupted**: inspect `wrapper.pid`, `child.pid`, and launch diagnostics before retrying. Accept only numeric `0` with a nonempty answer. `124` means deadline; `137` can mean forced kill. Failed-run output is partial.

To cancel, verify `child.pid` still identifies this run's GNU `timeout`, then send that PID `TERM`. Let the wrapper reap and publish status. After 10 seconds, escalate only against verified survivors; never use broad `pkill`.

Before releasing a writer, verify the wrapper (`wrapper.pid`) exited **and** no process remains in the managed group (`child.pid`). Inspect `ps -axo pid=,ppid=,pgid=,stat=,command=` filtered to that PID and PGID. A failed inspection or missing status is not proof of exit. A process that detaches can escape the group.

Read the concise answer first. Inspect actual edits (including after failure), verify evidence, and run outstanding checks. Don't finish with a writer still running or dump transcripts into the parent context.
