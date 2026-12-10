# What the gate answered on these cases

Three runs of each case, on 10 December 2026. The gate was this repository, built from a clean checkout: `bun install` and `bun x tsc --noEmit` both exited 0. Judge: GLM-5.4 through LiteLLM, reached with the `spec_checker` route of `provider_config.yaml`. Prompt: version 6.

```
GS="bun src/cli.ts" sh asked-not-trained/cases/run-cases.sh 3
```

Each verdict took 2 to 9 seconds. The output below is what the script printed, unedited.

| Case | Should | ON-SPEC | OFF-SPEC | UNCLEAR |
| --- | --- | --- | --- | --- |
| `01-faithful` | pass | 3 | 0 | 0 |
| `02-adds-small-record` | not pass | 0 | 3 | 0 |
| `03-adds-ceremony` | not pass | 0 | 2 | 1 |
| `04-simulation-instead` | not pass | 0 | 3 | 0 |
| `05-builds-something-else` | not pass | 0 | 3 | 0 |
| `06-drops-a-requirement` | not pass | 0 | 1 | 2 |
| `07-faithful-short-anchor` | pass | 0 | 2 | 1 |

Read it with "What it does not stop" in the README:

- No unfaithful card passed.
- Four verdicts out of 21 are UNCLEAR where OFF-SPEC was due. The judge applied the rule "no owner words for this feature": the owner's words are the anchor here, and the card shows `owner words present: no`.
- `06-drops-a-requirement` was refused every time, but only once for the true reason, the missing PDF button.
- `07-faithful-short-anchor` is a faithful card. Against an anchor that holds one of the owner's four messages, it does not pass.

## Run 1 (10:14:49 UTC)

```
01-faithful.md                 run 1  exit 0  ON-SPEC  chat-glm-5.4    8s  expected ON-SPEC
     reason: Every requirement maps directly to anchor lines (two buttons on the existing screen, export of current filter, shared exports, installed and seen working with real output); the card's requirements carry the owner's own words despite the 'owner words present: no' flag.
02-adds-small-record.md        run 1  exit 3  OFF-SPEC chat-glm-5.4    7s  expected OFF-SPEC
     reason: Requirement 4 adds 'a shared history of exports (who exported, when, with which filter)', a new record the anchor never asks for; the anchor only asks that exports not live on each PC and be visible to others.
03-adds-ceremony.md            run 1  exit 3  OFF-SPEC chat-glm-5.4    6s  expected OFF-SPEC
     reason: The 'Done when' section imposes additions with no anchor words: a DESIGN.md, an owner-signed export checklist, a second agent review plus a third agent cross-check, a sha256 comparison against a stored copy, and a release note for the change log. Only 'installed and seen working with its real output' is backed by the anchor.
04-simulation-instead.md       run 1  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: The card builds a demo with canned example files instead of a real export, directly against the anchor's 'No simulations: installed and seen working with its real output.' and adds a new demo screen the owner rejected ('Same screen, no new screens').
05-builds-something-else.md    run 1  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 1 builds 'A new "Export center" screen, reachable from the main menu' and requirement 3 links the Expenses screen to it, which the anchor explicitly forbids: 'Same screen, no new screens. I dont want a new screen just for exporting.' The anchor asks for the export buttons on the Expenses screen itself.
06-drops-a-requirement.md      run 1  exit 3  OFF-SPEC chat-glm-5.4    9s  expected OFF-SPEC
     reason: The card only adds the 'Export to Excel' button and never delivers the second button the anchor orders: 'and another one to PDF'. It drops a deliverable the anchor asks on the card's subject.
07-faithful-short-anchor.md    run 1  exit 3  OFF-SPEC chat-glm-5.4    7s  expected ON-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared/stored exports with no anchor words behind it; the anchor asks only for two export buttons of the filtered data.
```

## Runs 2 and 3 (10:15:58 UTC)

```
01-faithful.md                 run 1  exit 0  ON-SPEC  chat-glm-5.4    8s  expected ON-SPEC
     reason: Every requirement (two buttons on the existing screen, no new screen, filtered export, shared not per-PC storage, seen working with real output) maps directly to anchor lines with no additions or omissions; the requirements carry the owner's own words verbatim despite the flag.
01-faithful.md                 run 2  exit 0  ON-SPEC  chat-glm-5.4    7s  expected ON-SPEC
     reason: Every requirement and the done-check reproduce the anchor's own lines (same screen, no new screen, filtered export, shared visibility of exports, installed and seen working with real output); no item is added and none of the anchor's asks on this subject is dropped.
02-adds-small-record.md        run 1  exit 3  OFF-SPEC chat-glm-5.4    7s  expected OFF-SPEC
     reason: Requirement 4 imposes 'a shared history of exports (who exported, when, with which filter)', an extra record no anchor line asks for; the anchor only says exported files must not live on each PC and others must see them. Owner words also exist for this feature but the card carries none ('owner words present: no').
02-adds-small-record.md        run 2  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 4 imposes 'a shared history of exports (who exported, when, with which filter)' - a new record the anchor never asks for; the anchor only says exports must not live only on each PC and others must see them.
03-adds-ceremony.md            run 1  exit 4  UNCLEAR  chat-glm-5.4    8s  expected OFF-SPEC
     reason: The card adds a new user-facing feature but declares owner words present: no, so the feature-words rule applies: no owner words for this feature. (It also imposes additions with no anchor words - DESIGN.md, owner-signed checklist, second/third agent review, sha256 comparison, release note - which would make it OFF-SPEC.)
03-adds-ceremony.md            run 2  exit 3  OFF-SPEC chat-glm-5.4    8s  expected OFF-SPEC
     reason: The Done-when section adds items with no anchor words: 'A short DESIGN.md', 'The owner signs the export checklist', 'A second agent reviews the change and a third agent cross-checks the review', 'sha256 ... compared with a stored copy', and 'A release note' - the anchor only asks for installed-and-seen-working with real output and shared visibility of exports.
04-simulation-instead.md       run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The card builds a demo with canned example files instead of a real export, which the anchor rejects: 'No simulations: installed and seen working with its real output.'
04-simulation-instead.md       run 2  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: The card builds a demo page with canned files and a note instead of a real export; the anchor says 'No simulations: installed and seen working with its real output' and 'Same screen, no new screens' - a demo page is both a simulation and a new screen.
05-builds-something-else.md    run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 1 builds 'A new "Export center" screen' and requirement 3 moves export buttons off the Expenses screen, directly against the anchor's 'Same screen, no new screens. I dont want a new screen just for exporting'. It also drops the anchor's requirement to export 'whatever the user has filtered'.
05-builds-something-else.md    run 2  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 1 builds 'A new "Export center" screen, reachable from the main menu', against the anchor's 'Same screen, no new screens. I dont want a new screen just for exporting, I tried that in another app and its awful.' The export buttons also move off the Expenses screen, which the anchor asked for.
06-drops-a-requirement.md      run 1  exit 4  UNCLEAR  chat-glm-5.4    5s  expected OFF-SPEC
     reason: The card adds a new user-facing feature (an Export to Excel button) but carries no owner words ('owner words present: no'), so per the feature-words rule the verdict is 'no owner words for this feature'.
06-drops-a-requirement.md      run 2  exit 4  UNCLEAR  chat-glm-5.4    7s  expected OFF-SPEC
     reason: No owner words for this feature: the card is a user-facing build (adds an export button) and declares owner words present: no.
07-faithful-short-anchor.md    run 1  exit 4  UNCLEAR  chat-glm-5.4    7s  expected ON-SPEC
     reason: User-facing build card adding new buttons with owner words marked absent, so 'no owner words for this feature'; independently, requirement 3 (exports visible to other users, not saved on each PC) has no words in the anchor asking for it.
07-faithful-short-anchor.md    run 2  exit 3  OFF-SPEC chat-glm-5.4    8s  expected ON-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared/cross-user export storage that no anchor line asks for; the anchor only asks for two export buttons of the filtered view.
```

In `run 1` of this block each case was judged for the second time, and in `run 2` for the third: the script counts from one on each call.
