# Contributing to Gym

Thanks for your interest. Gym is a small, finished-enough app, so focused changes are the easiest to review: one fix or one feature per pull request.

## Before you start

- For anything bigger than a bug fix, open an issue first so we can agree on the approach.
- [docs/GOOD_FIRST_ISSUES.md](docs/GOOD_FIRST_ISSUES.md) lists concrete starter tasks.
- Be kind. This project follows the [Code of Conduct](CODE_OF_CONDUCT.md).

## Setup

You need a Mac with a recent Xcode (last verified with Xcode 27.2). Nothing else: there are no package dependencies.

```sh
git clone https://github.com/Parthmudgal15105/gym.git
cd gym
open mac/Gym.xcodeproj   # or ios/Gym.xcodeproj
```

To run on your own device, select the **Gym** target, open **Signing & Capabilities**, pick your team, and change the bundle identifier (`dev.parth.gymjournal`) to one you own. If you change it, update the bundle-ID assertion in `mac/verify.sh` / `ios/verify.sh` locally, or keep the original ID for check runs.

## Checks

Run these before opening a pull request. They build without code signing, so no Apple developer account is needed.

```sh
./mac/verify.sh                 # unsigned Release build for macOS + bundle checks + model checks
./ios/verify.sh                 # unsigned Debug build for the iOS Simulator + bundle checks + model checks
./tests/native-core-check.sh    # journal model round trip and validation, against tests/fixtures/demo-journal.json
```

CI runs the same scripts on every push and pull request.

## Code layout

- `Shared/` holds all app code. Both targets compile the same files; platform differences are `#if os(macOS)` / `#if os(iOS)` blocks.
- `Shared/Model.swift` and `Shared/Core.swift` are plain Swift (no UI) and are what the checks exercise. Keep logic there when you can.
- `Shared/Store.swift` is the only place that reads or writes the journal file.

## Data safety rules

Gym keeps people's training history, so changes to storage need extra care:

- Never write the journal without validating it first (`Core.validate`).
- Keep the file format backward compatible. Older backups, including the 1.0 web-app format, must still import.
- Never commit a real journal. Use or extend `tests/fixtures/demo-journal.json`, which is fictional.

## Style

Match the surrounding code. Prefer small views, plain value types, and clear names over comments. User-facing text should be short and plain.
