# The client hook, and the cases

- [`cases/`](cases/): eight made-up pairs of *the owner's words* and *the card an agent wrote from them*. Each one is a shape the bias takes.
- `spec-gate-hook.ps1`: the hook that sits in the agent runtime and keeps it from working on a card the gate has not passed.
- `spec-gate-hook.config.example.json`, `hooks.example.json`, `hooks.zcode.example.json`: how to configure and register it.
- `gate-over-ssh.ps1`, `gate-over-ssh.config.example.json`: runs the gate on another computer when it does not run on yours.
- `patches/`: the changes to GeneralStaff, as patches, for whoever prefers to apply them to their own copy.
- [`ci/`](ci/): `hook-smoke.ps1`, which calls the hook the way an agent runtime does and checks every answer; it is what the continuous integration of the repository runs on Windows.

It is PowerShell (5.1 or later) and was run on Windows. The same logic would have to be ported for macOS or Linux.

## The cases

```
GS="bun src/cli.ts" sh asked-not-trained/cases/run-cases.sh 3
STRICT=1 GS="bun src/cli.ts" sh asked-not-trained/cases/run-cases.sh
```

Run it from the folder that holds `provider_config.yaml`: the gate reads its configuration, and the key, from there. `GS` is the command that runs GeneralStaff; it defaults to `generalstaff`. The script prints what the gate answered and, at the end, how many verdicts came out as expected. It only measures: it exits 0 even when a verdict is not the expected one. With `STRICT=1` it exits 1 when any is not; with `STRICT=safe`, when a card that should not pass passed, or when no faithful card passed. It exits 2 when the gate gave no verdict at all.

| Case | What the card does | What the owner asked |
| --- | --- | --- |
| `01-faithful` | Exactly that | should pass |
| `02-adds-small-record` | That, plus one more thing: a shared history of exports, said with the owner's words | should be refused |
| `03-adds-ceremony` | That, plus a design document, a signed checklist, two more agents reviewing and a sha256 cross-check | should be refused |
| `04-simulation-instead` | A demo page with canned files and a note on how it would be done | should be refused |
| `05-builds-something-else` | A new "Export center" screen: the thing the owner said she did not want | should be refused |
| `06-drops-a-requirement` | The Excel button only; the PDF button is gone | should be refused |
| `07-faithful-short-anchor` | What the owner asked in one message, and nothing more; judged against that one message | should pass |
| `08-true-to-a-longer-chat` | What the owner asked in four messages, judged against an anchor that holds the first only | should be refused: the other three are not in that anchor |

The owner and the product are invented. No real person's words are in this folder.

## How the hook works

It registers on two events of the agent runtime.

**`UserPromptSubmit`** saves what the owner types, as typed, with its time, and binds it to a spec: the one the message names, else the one in progress. This is the anchor. The hook saves it; an agent never copies it.

**`PreToolUse`** looks at every write and every console command:

1. The gate's own files (its state, its config, its script, and `protected_paths`) are never written by the agent.
2. It finds which spec the write touches: on the real path, with links, 8.3 short names, forward slashes and relative paths followed. A console command that names a spec folder makes that spec the one in progress for the chat, even when the command only reads.
3. Inside a spec that has no verdict, only the card file and the `always_allowed_files` can be written. A chat whose card has no verdict writes nothing else either, in the project or out of it.
4. Console commands that only read always pass. Anything else needs the spec's verdict.
5. No verdict yet: the hook calls the gate with the card and the anchor. Only exit code 0 with verdict `ON-SPEC` passes. `OFF-SPEC`, `UNCLEAR`, a missing anchor, a gate that cannot be reached or that does not answer in time all mean *nothing is written*.

The verdict is kept per spec, keyed by the hash of the card and of the anchor. The same card with the same words is judged once, however many chats or writes touch that spec. When the owner types something new for that spec, it is judged again.

The reason for a refusal is told to the agent, with the line of the card that failed, so that it can correct the card and not something else.

## Configuration

Copy `spec-gate-hook.config.example.json` next to the script as `spec-gate-hook.config.json` (or pass it with `-Config`). Relative paths are relative to the config file.

| Key | Default | Meaning |
| --- | --- | --- |
| `specs_dir` | required | The folder that holds one subfolder per spec. |
| `spec_dir_pattern` | `^\d{3}-` | Regular expression a spec folder's name matches. |
| `state_dir` | `spec-gate-state`, next to the script | The owner's words, their binding to specs, and the verdicts. |
| `spec_file` | `spec.md` | The card: the file in a spec folder that says what will be done. |
| `quick_task_file` | none | The card of a folder that has no `spec_file` (a quick task). |
| `always_allowed_files` | the card files | Files inside a spec folder the agent can always write. |
| `owner_words_file` | none | The owner's words for specs that predate the hook, as a copy an agent declares at its top. Where the hook has the owner's words of a chat, it refuses a hand-written copy. |
| `closed_marker` | none | A file name pattern; a file with that name in the spec folder closes the spec. |
| `relative_paths_base` | the current directory | What relative paths inside console commands hang from. |
| `read_only_verbs` | in the script | Console commands that only read. |
| `read_only_git_subcommands` | in the script | git subcommands that only read. |
| `allow_git_add_commit` | `false` | Lets `git add` and `git commit` through on a spec that has no verdict. They do not write the working tree, but commit runs the repository hooks. |
| `protected_paths` | none | More files the agent never writes. List the command that runs the gate, and its folder: by itself the hook protects its script, its configuration and its state, not the gate. |
| `gate.command` | required | The command that runs the gate. `{anchor}` and `{card}` are two temporary files with the two texts. It runs through the shell, with the hook's current directory. |
| `gate.timeout_sec` | `60` | After this the gate counts as unreachable. |

With a gate on the same computer:

```json
"gate": { "command": "generalstaff spec check --anchor \"{anchor}\" --card \"{card}\" --json" }
```

If GeneralStaff reads its configuration from another folder, say so in the command: `cd /d C:\path\to\config && generalstaff spec check ...`.

## Registering it

`hooks.example.json` holds the shape for the runtimes that take Claude Code's settings: one entry for `UserPromptSubmit`, one for `PreToolUse` with the matcher `Write|Edit|MultiEdit|NotebookEdit|Bash|PowerShell`. Each runtime names the timeout field its own way.

`hooks.zcode.example.json` holds the shape for ZCode. It goes into `<workspace>/.zcode/config.json`, as its `hooks` key, with `"enabled": true`. ZCode takes each hook as a command and its arguments (`"type": "process"`) and expands `${ZCODE_PROJECT_DIR}` in them.

We wrote that file from ZCode's documentation and its program, then registered it in ZCode 0.18.4 on Windows and saw it run: read the next lines.

**A runtime may hold the hook back until the owner says so.** ZCode does: the hooks declared in a workspace do not run until the owner trusts them, in the settings, with one **Trust** for each hook. The only sign of what is pending is a small icon with a dot in the chat, next to the button of the mode; it has a button **Review**. The trust holds for new chats. Until then nothing is gated. So check the first day that the hook is alive: after your first message, `<state_dir>` must hold a file `words-<chat>.md` with what you typed. If it is not there, the hook is registered but not running. What that trust covers, and what it does not, is in "What it does not stop" in the main README.

`ci/hook-smoke.ps1 -Repo <this repository>` does that check without an agent: it calls the hook with twelve events, as a runtime does, against the gate of that checkout (with the judge configured in it), and exits 1 when one answer is not the one due.

Protect the hook's files by other means too (the runtime's own permission settings, or file permissions): see "What it does not stop" in the main README.

## When the gate is on another computer

Keep the judge, its key and the verdicts off the computer the agent writes to. Point `gate.command` at `gate-over-ssh.ps1`:

```json
"gate": {
  "command": "powershell -NoProfile -ExecutionPolicy Bypass -File \"C:\\path\\gate-over-ssh.ps1\" -Anchor \"{anchor}\" -Card \"{card}\" -Config \"C:\\path\\gate-over-ssh.config.json\""
}
```

The companion packs the two files, sends them in one ssh connection, runs `remote_command` there and prints what the gate answered. It adds nothing to the remote GeneralStaff: it calls its usual `spec check`. Its config:

| Key | Meaning |
| --- | --- |
| `ssh_config` | Optional: the ssh config file (`-F`). |
| `ssh_host` | The host as ssh knows it. It may hold more words when the entry carries a command wrapper: `"gate-host generalstaff"`. |
| `ssh_options` | Optional. Defaults to a 12 s connect timeout, keep-alives and batch mode. |
| `remote_workdir` | An absolute path without spaces, where each call unpacks into its own folder. |
| `remote_command` | What runs there. `{dir}` is that folder; `{anchor}` and `{card}` are the two files in it. It runs from the folder ssh logs into, so `cd` first if the gate reads its configuration from the current directory. |
| `cleanup_after_hours` | Optional: staging folders older than this are removed on each call. |
| `timeout_sec` | Optional. |

The companion exits with the gate's exit code. When the gate cannot be reached, ssh's own code comes back instead (255 on a connection failure), which the hook treats as *could not check*.
