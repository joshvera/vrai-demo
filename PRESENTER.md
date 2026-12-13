# Tally · Presenter setup

Install the private kit outside the repository. Keep its `answer-key.md`
next to `cases/` and `extras/` under
`${XDG_STATE_HOME:-$HOME/.local/state}/vrai-demo/`. To rehearse with a
separate copy, set `TALLY_DEMO_STATE` only in the presenter terminal.

Setup requires macOS 14+, Swift 6.4, Rust with edition 2024, Python 3.9+,
Bash, just, Xcode, XcodeGen and an iPhone simulator with iOS 17+. Run
`just setup` from the committed, fixed presenter revision. It uses the local
Spock binary or the absolute path in `SPOCK`. Building a missing Spock
installation requires network access and Rust 1.97+.

Run `just bug` with port 8080 free. Use `just bug ID` to select an exercise
from the answer key.
Use `just bug ID headless` to prepare a workspace without launching the
phone. The workspace has its own history and a copy of the local Spock
binary when available. Keep the presenter checkout and terminal out of the
agent session.

Follow the [live walkthrough](README.md) for the taps, session prompt and
comparison. Stopping leaves the most recent answer available to reveal
and preserves any workspace edits.
