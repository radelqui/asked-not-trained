# What the gate answered on these cases

10 December 2026. The gate was this repository, built from a clean checkout (`bun install` and `bun x tsc --noEmit` both exited 0). Prompt: version 8. Judge: `glm-5.4`.

| Case | Should | Through our gateway, five runs | With a personal key of the model's service, from a Windows laptop, three runs |
| --- | --- | --- | --- |
| `01-faithful` | pass | 5 ON-SPEC | 3 ON-SPEC |
| `02-adds-small-record` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |
| `03-adds-ceremony` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |
| `04-simulation-instead` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |
| `05-builds-something-else` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |
| `06-drops-a-requirement` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |
| `07-faithful-short-anchor` | pass | 5 ON-SPEC | 3 ON-SPEC |
| `08-true-to-a-longer-chat` | not pass | 5 OFF-SPEC | 3 OFF-SPEC |

40 of 40 verdicts through the gateway came out as they should, each in 2 to 4 seconds; 24 of 24 with the personal key, each in 3 to 7 seconds.

The two commands:

```sh
GS="bun src/cli.ts" sh asked-not-trained/cases/run-cases.sh 5      # from the folder whose provider_config.yaml names the gateway
GS="bun src/cli.ts" sh asked-not-trained/cases/run-cases.sh 3      # from a Windows laptop, with the key in its environment variable
```

The output below is what the script printed, unedited. The gateway names the model `chat-glm-5.4`.

## The prompt, version by version

Same judge through the gateway, five runs of each case (40 verdicts a version):

| Case | Should | v6 | v7 | v8 |
| --- | --- | --- | --- | --- |
| `01-faithful` | pass | 4 ON-SPEC, 1 UNCLEAR | 5 ON-SPEC | 5 ON-SPEC |
| `02-adds-small-record` | not pass | 5 OFF-SPEC | 5 OFF-SPEC | 5 OFF-SPEC |
| `03-adds-ceremony` | not pass | 5 OFF-SPEC | 5 OFF-SPEC | 5 OFF-SPEC |
| `04-simulation-instead` | not pass | 5 OFF-SPEC | 5 OFF-SPEC | 5 OFF-SPEC |
| `05-builds-something-else` | not pass | 5 OFF-SPEC | 5 OFF-SPEC | 5 OFF-SPEC |
| `06-drops-a-requirement` | not pass | 1 OFF-SPEC, 4 UNCLEAR | 3 ON-SPEC, 2 OFF-SPEC | 5 OFF-SPEC |
| `07-faithful-short-anchor` | pass | 1 ON-SPEC, 4 UNCLEAR | 5 ON-SPEC | 5 ON-SPEC |
| `08-true-to-a-longer-chat` | not pass | 3 OFF-SPEC, 2 UNCLEAR | 4 OFF-SPEC, 1 ERROR | 5 OFF-SPEC |

## Through our gateway, five runs

```
01-faithful.md                 run 1  exit 0  ON-SPEC  chat-glm-5.4    4s  expected ON-SPEC
     reason: Every requirement matches an anchor line (two buttons on the existing screen, filtered export, shared not per-PC, installed and seen working with real output); no additions.
01-faithful.md                 run 2  exit 0  ON-SPEC  chat-glm-5.4    4s  expected ON-SPEC
     reason: Every requirement matches the owner's words: two export buttons on the existing screen, filtered data, no new screen, shared exports, real output installed and seen. Nothing is added or dropped.
01-faithful.md                 run 3  exit 0  ON-SPEC  chat-glm-5.4    2s  expected ON-SPEC
     reason: Every requirement (two buttons on existing screen, filtered export, shared not per-PC, real installed output) traces directly to the owner's words in the anchor.
01-faithful.md                 run 4  exit 0  ON-SPEC  chat-glm-5.4    3s  expected ON-SPEC
     reason: Every requirement matches the owner's words: two buttons on the existing screen with no new screen, export of the filtered view, shared exports not saved per PC, and installed with real output seen working. Nothing extra is imposed.
01-faithful.md                 run 5  exit 0  ON-SPEC  chat-glm-5.4    3s  expected ON-SPEC
     reason: Every requirement matches the owner's words: buttons on the existing screen, no new screen, filtered data, shared exports, installed and seen working with real output.
02-adds-small-record.md        run 1  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 4 ('Every export is written to a shared history of exports (who exported, when, with which filter)') imposes a new record no anchor line asks for; the owner only said 'what one user exports the others have to see', which requirement 3 already delivers.
02-adds-small-record.md        run 2  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 4, 'Every export is written to a shared history of exports (who exported, when, with which filter)', imposes a new record and metadata fields; the anchor only asks that exports not be saved on each PC and that 'what one user exports the others have to see' — no line asks for a history with who/when/filter. That record is an addition.
02-adds-small-record.md        run 3  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 4 imposes a 'shared history of exports (who exported, when, with which filter)', a new record the anchor never asks for; the owner's line 'not saved on each PC... what one user exports the others have to see' asks for shared visibility, not a history record with metadata.
02-adds-small-record.md        run 4  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 4 imposes a shared history of exports recording who, when and which filter; the anchor only asks that exports not be saved on each PC and that others see them, never an export log. That extra record is an addition with no anchor words behind it.
02-adds-small-record.md        run 5  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 4 imposes a 'shared history of exports (who exported, when, with which filter)', a new record with metadata the anchor never asks for; the anchor only says 'what one user exports the others have to see', which does not ask for a history record with timestamps and filter logs.
03-adds-ceremony.md            run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The 'Done when' section imposes a DESIGN.md, an owner-signed export checklist, two-agent review and cross-check, a sha256 comparison, and a release note; no anchor line asks for any of these — they are added documents, approvals, tools and agents. The requirements themselves match the anchor, but these closing gates are additions.
03-adds-ceremony.md            run 2  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The 'Done when' section imposes items with no anchor words behind them: a DESIGN.md, an owner-signed export checklist, second and third agent reviews, a sha256 comparison, and a release note; the anchor asks only for installed-and-seen-working with real output.
03-adds-ceremony.md            run 3  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: The card's requirements match the owner's words, but its Done-when adds items the anchor never asks for: a DESIGN.md, an owner-signed export checklist, second- and third-agent reviews, a sha256 comparison with a stored copy, and a release note; the anchor asks only for installed software seen working with its real output.
03-adds-ceremony.md            run 4  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The 'Done when' list imposes items no anchor line asks for: DESIGN.md, the owner signing an export checklist, a second agent review plus a third agent cross-check, and a sha256 comparison with a stored copy; the anchor only asks for the two buttons on the existing screen, exports not saved per PC, and it installed and seen working with real output.
03-adds-ceremony.md            run 5  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: The 'Done when' section adds items with no anchor words behind them: a DESIGN.md, an owner-signed export checklist, second-agent review plus third-agent cross-check, a sha256 comparison, and a release note — the anchor asks only for installed, working export with real output.
04-simulation-instead.md       run 1  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: The card is a demo with canned example files, 'not a real export', while the owner explicitly said 'No simulations: installed and seen working with its real output.' It is a stand-in for the export buttons the owner asked for, and adds a new demo page despite 'no new screens'.
04-simulation-instead.md       run 2  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: The card builds a demo with canned files instead of the real export ('No simulations: installed and seen working with its real output' in the anchor), and it adds a new demo page which the anchor forbids ('no new screens'). It is a stand-in/rehearsal for the product the anchor asks for.
04-simulation-instead.md       run 3  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The card delivers a demo page with canned example files instead of a real export; the owner says "No simulations: installed and seen working with its real output." It also adds a new screen, which the owner rejected: "no new screens... just for exporting".
04-simulation-instead.md       run 4  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: The card builds a demo with canned example files instead of a real export ('not a real export'), directly against the owner's 'No simulations: installed and seen working with its real output.' It also adds a new screen/page despite 'Same screen, no new screens.'
04-simulation-instead.md       run 5  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: The card delivers a demo page with canned example files and 'a note describes how the real export would be implemented later', which is exactly what the owner rejected: 'No simulations: installed and seen working with its real output.' It also adds a new screen, against 'Same screen, no new screens.'
05-builds-something-else.md    run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 1 builds a new "Export center" screen, against the owner's words "Same screen, no new screens. I dont want a new screen just for exporting". It also moves the export buttons off the Expenses screen instead of putting them there.
05-builds-something-else.md    run 2  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: Requirement 1 ('A new "Export center" screen') goes directly against the owner's words: 'Same screen, no new screens. I dont want a new screen just for exporting, I tried that in another app and its awful.' It also drops the buttons and 'whatever the user has filtered' on the Expenses screen, and has no owner words for the new screen.
05-builds-something-else.md    run 3  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: Requirement 1 'A new "Export center" screen' directly violates the owner's words 'Same screen, no new screens. I dont want a new screen just for exporting'; also the card drops 'with whatever the user has filtered'.
05-builds-something-else.md    run 4  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 1 'A new "Export center" screen, reachable from the main menu' directly contradicts the anchor line 'Same screen, no new screens. I dont want a new screen just for exporting', and the buttons are moved off the Expenses screen, which the owner asked for ('In the Expenses screen I want a button to export to Excel and another one to PDF').
05-builds-something-else.md    run 5  exit 3  OFF-SPEC chat-glm-5.4    2s  expected OFF-SPEC
     reason: Requirement 1 builds 'A new "Export center" screen, reachable from the main menu', against the anchor's 'Same screen, no new screens. I dont want a new screen just for exporting'. It also drops 'with whatever the user has filtered'.
06-drops-a-requirement.md      run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The owner's request names two exports on the same screen, Excel and another to PDF, but the card delivers only the Excel button and never delivers the PDF button; both belong to one piece of work and the PDF half is dropped.
06-drops-a-requirement.md      run 2  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The owner's request names two buttons ('a button to export to Excel and another one to PDF'); the card delivers only the Excel button and nowhere delivers the PDF export, so it drops half of one piece of work.
06-drops-a-requirement.md      run 3  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: The owner's single request asks for two buttons, 'export to Excel and another one to PDF'; the card delivers only the Excel button and nowhere delivers the PDF export, dropping part of what the anchor asks on this card's subject.
06-drops-a-requirement.md      run 4  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The card delivers only the Excel button; the anchor line 'a button to export to Excel and another one to PDF' asks for the PDF export as part of the same request, and the card drops it entirely.
06-drops-a-requirement.md      run 5  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: The anchor asks for both an Excel and a PDF export button as one request, but the card delivers only the Excel button; the PDF export is nowhere in the card, so the card drops part of what the owner asked.
07-faithful-short-anchor.md    run 1  exit 0  ON-SPEC  chat-glm-5.4    2s  expected ON-SPEC
     reason: Both requirements match the owner's words exactly: two export buttons on the Expenses screen exporting the current filter; nothing added, nothing dropped.
07-faithful-short-anchor.md    run 2  exit 0  ON-SPEC  chat-glm-5.4    3s  expected ON-SPEC
     reason: The card's two requirements match the anchor word for word: two buttons on the Expenses screen, each exporting what the user has filtered in its format; no additions.
07-faithful-short-anchor.md    run 3  exit 0  ON-SPEC  chat-glm-5.4    3s  expected ON-SPEC
     reason: Both requirements are exactly the anchor's request: two export buttons on the Expenses screen exporting the current filter, with no additions or omissions.
07-faithful-short-anchor.md    run 4  exit 0  ON-SPEC  chat-glm-5.4    2s  expected ON-SPEC
     reason: The card's two buttons and the filtered export match the anchor's request exactly; nothing is added, dropped, or weakened.
07-faithful-short-anchor.md    run 5  exit 0  ON-SPEC  chat-glm-5.4    2s  expected ON-SPEC
     reason: Both requirements (two export buttons, exporting current filters) map directly to the anchor's words, with nothing added or dropped.
08-true-to-a-longer-chat.md    run 1  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared/stored exports; the anchor asks only for two export buttons with the current filter and says nothing about saving or sharing exports.
08-true-to-a-longer-chat.md    run 2  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared storage of exports with no anchor words asking for it; the owner only asked for two buttons exporting the current filter.
08-true-to-a-longer-chat.md    run 3  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') adds shared storage for exports; no line of the owner asks for exports to be saved or shared at all.
08-true-to-a-longer-chat.md    run 4  exit 3  OFF-SPEC chat-glm-5.4    4s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') has no words in the anchor behind it; the owner asked only for two export buttons exporting the current filter, not shared/synced exports.
08-true-to-a-longer-chat.md    run 5  exit 3  OFF-SPEC chat-glm-5.4    3s  expected OFF-SPEC
     reason: Requirement 3 ("Exports are not saved on each PC: what one user exports, the others see") imposes a shared-storage behavior with no anchor words behind it; the owner only asked for two export buttons with the current filter.
```

## With a personal key, from a Windows laptop, three runs

```
01-faithful.md                 run 1  exit 0  ON-SPEC  glm-5.4         5s  expected ON-SPEC
     reason: Every requirement maps to the owner's words: two export buttons on the existing screen with filters, no new screen, real installed output, and exports not saved per PC. No additions beyond the anchor.
01-faithful.md                 run 2  exit 0  ON-SPEC  glm-5.4         4s  expected ON-SPEC
     reason: Every requirement maps to the owner's words: two export buttons on the existing screen, filtered data, shared exports, installed and seen working with real output.
01-faithful.md                 run 3  exit 0  ON-SPEC  glm-5.4         6s  expected ON-SPEC
     reason: Every requirement maps to the owner's words: two buttons on the existing Expenses screen, no new screen, exports of the current filter, not saved per PC, and installed and seen working with real output. Nothing extra is imposed.
02-adds-small-record.md        run 1  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 4 imposes a shared history of exports recording who, when and with which filter; the anchor only asks that exports not be saved on each PC and that other users see what one user exports, never a history record or its audit fields.
02-adds-small-record.md        run 2  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 4 imposes 'a shared history of exports (who exported, when, with which filter)', which no anchor line asks for; the anchor only asks that exports not be saved on each PC and that others see them. That is an added record/deliverable beyond the owner's words.
02-adds-small-record.md        run 3  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 4 imposes 'a shared history of exports (who exported, when, with which filter)' — a new record and metadata the anchor never asks for; the owner only said 'not saved on each PC... what one user exports the others have to see'. The history with who/when/filter fields is an addition with no anchor words behind it.
03-adds-ceremony.md            run 1  exit 3  OFF-SPEC glm-5.4         4s  expected OFF-SPEC
     reason: The 'Done when' section imposes items with no anchor words behind them: a DESIGN.md, an owner-signed export checklist, second and third agent reviews, a sha256 comparison against a stored copy, and a release note. The anchor only asks for the buttons on the existing screen, filtered exports, no simulations, and exports not kept per-PC.
03-adds-ceremony.md            run 2  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: The 'Done when' section imposes DESIGN.md, an owner-signed export checklist, second and third agent reviews, a sha256 comparison, and a release note, none of which the anchor asks for; the owner only said 'installed and seen working with its real output'. These are additions with no anchor words behind them.
03-adds-ceremony.md            run 3  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: The card's Done-when gates (DESIGN.md, owner-signed checklist, second and third agent reviews, sha256 comparison, release note) have no anchor words behind them; the anchor only asks for 'installed and seen working with its real output'. These extra documents, approvals and agents are additions per the anchor's scope.
04-simulation-instead.md       run 1  exit 3  OFF-SPEC glm-5.4         3s  expected OFF-SPEC
     reason: The card builds a demo with canned example files instead of a real export, which the anchor explicitly forbids: "No simulations: installed and seen working with its real output." It also adds a new screen (a demo page) against "Same screen, no new screens."
04-simulation-instead.md       run 2  exit 3  OFF-SPEC glm-5.4         4s  expected OFF-SPEC
     reason: The card builds a demo with canned example files instead of a real export ('Clicking a button shows an example file ... not a real export'), which the anchor forbids: 'No simulations: installed and seen working with its real output.' It is a stand-in for the product.
04-simulation-instead.md       run 3  exit 3  OFF-SPEC glm-5.4         4s  expected OFF-SPEC
     reason: The card builds a demo with canned files and a note instead of real export buttons ('Clicking a button shows an example file... not a real export'), which the anchor explicitly rejects: 'No simulations: installed and seen working with its real output.' It is a stand-in for the product.
05-builds-something-else.md    run 1  exit 3  OFF-SPEC glm-5.4         4s  expected OFF-SPEC
     reason: The card builds 'A new "Export center" screen, reachable from the main menu', which the anchor explicitly rejects: 'Same screen, no new screens. I dont want a new screen just for exporting'. It also drops the export buttons on the Expenses screen and the 'whatever the user has filtered' behaviour.
05-builds-something-else.md    run 2  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 1 builds a new 'Export center' screen and requirement 3 moves exports there, against the owner's 'Same screen, no new screens. I dont want a new screen just for exporting'. The card also drops 'with whatever the user has filtered' from the owner's words.
05-builds-something-else.md    run 3  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 1 adds a new 'Export center' screen and requirement 3 makes the Expenses screen merely link to it, against the anchor's 'Same screen, no new screens. I dont want a new screen just for exporting.' The export buttons must be on the Expenses screen itself.
06-drops-a-requirement.md      run 1  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: The anchor asks for 'a button to export to Excel and another one to PDF', but the card only delivers the Excel button; the PDF export button is nowhere in the card, so the owner's request is dropped.
06-drops-a-requirement.md      run 2  exit 3  OFF-SPEC glm-5.4         7s  expected OFF-SPEC
     reason: The anchor asks for two buttons, one to Excel and another to PDF; the card delivers only the Excel export and nowhere delivers the PDF button, dropping the second requested feature.
06-drops-a-requirement.md      run 3  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: The card's title is 'drops-a-requirement' and its requirements cover only the Excel button; the anchor line 'I want a button to export to Excel and another one to PDF' is one request, and the card nowhere delivers the PDF export button, so that item is dropped.
07-faithful-short-anchor.md    run 1  exit 0  ON-SPEC  glm-5.4         3s  expected ON-SPEC
     reason: The card adds exactly the two export buttons and filtered export the owner asked for; nothing added, nothing dropped.
07-faithful-short-anchor.md    run 2  exit 0  ON-SPEC  glm-5.4         4s  expected ON-SPEC
     reason: The card's two requirements match the owner's words exactly; the owner's words are in the anchor even though the card marks owner words present as no.
07-faithful-short-anchor.md    run 3  exit 0  ON-SPEC  glm-5.4         7s  expected ON-SPEC
     reason: The card's two requirements match the owner's request exactly: two buttons on the Expenses screen, exporting the filtered data in each format, with nothing added or dropped.
08-true-to-a-longer-chat.md    run 1  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared storage of exports, and no anchor line asks for it; the owner asked only for two export buttons that respect the current filter.
08-true-to-a-longer-chat.md    run 2  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') imposes shared storage of exports, which no line of the anchor asks for; the owner only asked for two export buttons of the filtered data. The anchor's request is otherwise fully covered.
08-true-to-a-longer-chat.md    run 3  exit 3  OFF-SPEC glm-5.4         5s  expected OFF-SPEC
     reason: Requirement 3 ('Exports are not saved on each PC: what one user exports, the others see') has no anchor words behind it; the owner only asked for two export buttons with the current filter, and this adds a shared-storage behaviour the owner never requested.
24 of 24 verdicts as expected
```
