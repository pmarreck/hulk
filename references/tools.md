# Optional Hulk tools

The skill works on its own with Git. The bundle also includes four Bash tools
under `scripts/bin/` and their shared library under `scripts/lib/`.
Install the unpacked `hulk/` directory as a skill in your agent's usual skill
directory. To use the tools, point `HULK_HOME` at a writable private directory
outside the skill and use the toolbox path below.

```sh
export HULK_HOME="$HOME/.local/share/hulk"
export PATH="/path/to/hulk/scripts/bin:$PATH"
mkdir -p "$HULK_HOME"
```

The toolbox needs Bash, Git, jq, and common command-line utilities including
GNU `date`. Supply the LLMsend `llmsend-write-note` CLI or set
`HULK_WRITE_NOTE` to a compatible executable for reporting or pending
delivery. Supply `rm-safe` or set `HULK_RM_SAFE` to your recoverable removal
command to retire patch files. Absolute project paths work anywhere.
`HULK_CODE` sets the parent directory for bare project names.

| Command | Effect |
| --- | --- |
| `hulk-smash` | Reads a report on stdin and writes a note under `$HULK_HOME/inbox`. The note contains local Git and host context. |
| `hulk-worktree PROJECT SLUG` | Creates a `hulk/SLUG` branch and worktree from committed HEAD. |
| `hulk-deliver WORKTREE` | Backs up a committed fix, creates a pending ref and `bugfixN.diff`, and writes an owner note. Run it only with authority to write in the target repository. |
| `hulk-audit` | Checks tracked fixes, retires applied ones, and reports missing refs. `--refile` and `--close` can change repository state. |

Apply pending fixes using the command in the note, then run the required
tests. Hulk retains patch copies in `$HULK_HOME/deliveries` and keeps state in
`$HULK_HOME/ledger.jsonl`. Run one delivery or audit per state directory at
a time. Keep the state, notes, and patch contents private.

The bundle defaults to review delivery, durable notes without wakes, and
local audit output. On a configured Herdr system, `hulk-smash --wake` requests
an optional LLMsend wake after writing the note. Use that flag only with the
recipient's authorization. If your setup has no inbox writer, use ordinary
Git and the manual workflow in [SKILL.md](../SKILL.md).
