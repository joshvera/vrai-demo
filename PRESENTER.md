# Tally · Presenter setup

Install the private kit outside the repository. Keep its `answer-key.md`
next to `cases/` and `extras/` under
`${XDG_STATE_HOME:-$HOME/.local/state}/vrai-demo/`. To rehearse with a
separate copy, set `TALLY_DEMO_STATE` only in the presenter terminal.

From the committed, fixed presenter revision, run `just setup`, then
`just bug`. Use `just bug ID` to select an exercise from the answer key.
Use `just bug ID headless` to prepare a workspace without launching the
phone. In either case, start Codex in the printed workspace and paste only
the report from `prompts/find-the-bug.md`. The workspace has its own history
and a copy of the local Spock binary when available. Keep the presenter
checkout and terminal out of the agent session.

Follow the [taps and comparison](DEMO.md#user-driven-path). To automate the
taps, run `just bug-taps A B` inside the printed workspace immediately after
a phone launch, passing the two expected totals from the key. For the clean
comparison use `just bug-taps 2 2`. Run `just bug-reveal`, `just fixed` and
`just bug-stop` from the presenter checkout. Stopping leaves the most recent
answer available to reveal and preserves any workspace edits. Remove old
temporary workspaces after review.

For the scripted rehearsal use the commands in the private answer key and
the [demo schedule](DEMO.md#scripted-backup). Use the presenter checkout's
own Git history for the feature stages and historical repair guard.
