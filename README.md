<div align="center">

<img src="docs/media/icon.png" width="96" alt="Gym app icon">

# Gym

**A private workout journal for iPhone and Mac. Tap a date, pick what you trained, log your sets.**

[![License: MIT](https://img.shields.io/badge/license-MIT-blue.svg)](LICENSE)
![Platforms](https://img.shields.io/badge/platforms-iOS%2017%2B%20%7C%20macOS%2014%2B-lightgrey.svg)
[![Release](https://img.shields.io/github/v/release/Parthmudgal15105/gym?include_prereleases&sort=semver)](https://github.com/Parthmudgal15105/gym/releases)
[![Stars](https://img.shields.io/github/stars/Parthmudgal15105/gym?style=social)](https://github.com/Parthmudgal15105/gym/stargazers)

<img src="docs/media/hero.png" alt="Gym on the Mac: a month calendar with trained body parts on each day, and the selected day's exercises on the right">

</div>

## The story

I built Gym on my own because I wanted a workout log that is fast to fill in and keeps everything on my device: no account, no subscription, no server. I submitted it to the App Store for iPhone and Mac in November 2026, but it wasn't accepted. Workout logging is a crowded category, so rather than reshape the app, I'm releasing it here, free and open source, for anyone who wants it or wants to build on it.

The builds I submitted were a web app inside a native shell. While they were in review I rewrote the app in native SwiftUI, with Siri and Shortcuts support. That native version is what this repository contains. It was never released.

## Features

- **Calendar first.** A month view shows which body parts you trained on each day. Double-click (or double-tap) a date, or select it and choose **Open workout**.
- **Fast logging.** Pick body parts (chest, back, triceps, biceps, legs, shoulders, abs) and Gym adds your usual exercises with blank sets. Fill in weight and reps, add a set, or add a one-off exercise for that day.
- **Honest units.** Plates, total kg, kg per dumbbell, kg per side and bodyweight are kept apart, so progress charts only compare like with like. Sets with unknown reps stay blank and never count as done.
- **Insights.** Workout days, sets, weekly activity, body-part balance, per-exercise history, bodyweight and measurement check-ins, and notes on discomfort.
- **Your defaults.** Profile holds the default exercises for each body part. Editing them changes future workouts only; past ones stay as they were.
- **Siri and Shortcuts.** "Log chest in Gym" or "Log a full workout in Gym" adds today's session without opening the app (App Intents).
- **Backups you control.** Export the whole journal as JSON and restore it on another device. Restore validates the file and keeps the previous journal as a safety copy. Older backup formats, including the 1.0 web app's, still import.
- **Private by design.** No accounts, analytics or network code. The Mac app is sandboxed with no network entitlement, and both apps ship a privacy manifest.

| Workout | Insights | Calendar |
|---|---|---|
| <img src="docs/media/iphone-workout.jpg" width="230" alt="Logging sets for an exercise on iPhone"> | <img src="docs/media/iphone-insights.jpg" width="230" alt="Insights on iPhone"> | <img src="docs/media/iphone-calendar.jpg" width="230" alt="Calendar on iPhone"> |

<sub>Screenshots are from the 1.0 App Store submission, with a fictional demo journal. The native SwiftUI version in this repo is a port of this design.</sub>

## Install

**Mac**

- Download the notarized DMG from [Releases](https://github.com/Parthmudgal15105/gym/releases), or
- Use Homebrew:

  ```sh
  brew tap parthmudgal15105/tap
  brew trust parthmudgal15105/tap   # Homebrew 7+ asks once for any third-party tap
  brew install --cask parthmudgal15105/tap/gym
  ```

**iPhone**

Gym isn't on the App Store, so build it from source and run it on your phone from Xcode (see below). A free Apple ID is enough for personal installs, though apps signed that way need re-signing every 7 days.

### Build from source

Requirements: a Mac with a recent Xcode (last verified with Xcode 27.2). There are no third-party dependencies.

```sh
git clone https://github.com/Parthmudgal15105/gym.git
cd gym
open mac/Gym.xcodeproj     # Mac app
open ios/Gym.xcodeproj     # iPhone app
```

To run on a device, select the **Gym** target, open **Signing & Capabilities**, choose your own team, and change the bundle identifier (`dev.parth.gymjournal`) to one you own. The projects ship with an empty `DEVELOPMENT_TEAM` on purpose.

To build without signing, as CI does:

```sh
xcodebuild -project mac/Gym.xcodeproj -scheme Gym -configuration Release \
  -destination 'generic/platform=macOS' CODE_SIGNING_ALLOWED=NO build
xcodebuild -project ios/Gym.xcodeproj -scheme Gym -configuration Debug \
  -destination 'generic/platform=iOS Simulator' CODE_SIGNING_ALLOWED=NO build
```

## Usage

1. Open Gym. Today is selected on the calendar.
2. Double-click a date (or use **Log today**) and choose the body parts you trained. Your default exercises appear with empty sets.
3. Expand an exercise and enter weight and reps. Use **+** for another set, or add an exercise just for this workout.
4. Check **Insights** for your month, and **Profile** to change default exercises or record bodyweight and measurements.
5. Use **Back up your data** now and then. **Restore a backup** brings a journal back on any device.

With Siri: "Log legs in Gym", "I trained back in Gym", or "Log a full workout in Gym". The same actions are in the Shortcuts app.

## Architecture

```
Shared/            All app code, compiled into both targets
  Model.swift        Journal, Session, Exercise, Set, units; Codable, matches the JSON backup format
  Core.swift         Pure logic: validation, summaries, defaults, legacy import (no UI)
  Store.swift        The only reader/writer of the journal file (atomic writes + previous copy)
  GymIntents.swift   App Intents for Siri and Shortcuts
  *Screen.swift      Calendar, Insights, Profile, plus the workout sheet and editors
  Theme.swift        Design tokens (dark first, light supported)
  Resources/         Exercise illustration atlases
ios/               Xcode project for iPhone (iOS 17+, iPhone only, portrait)
mac/               Xcode project for Mac (macOS 14+, sandboxed)
tests/             native-core-check: model round trip and validation against a fictional fixture
```

- **SwiftUI with the Observation framework.** `JournalStore` is a single `@Observable` store shared by the app and the App Intents, so a Siri log and the open window always agree.
- **One JSON file.** The journal lives at `Application Support/Gym/journal.json` (inside the sandbox container on Mac). Every change is validated, written atomically, and the prior version is kept as `journal-previous.json`.
- **No dependencies.** Only Apple frameworks: SwiftUI, Observation, AppIntents, UniformTypeIdentifiers.

## Status

Gym is **not actively maintained as a product**. It builds and its checks pass, but there's no release schedule and no App Store listing. Issues and pull requests are welcome, and I'll review them as time allows.

Known gaps:

- The Mac file import and export panels and real Siri invocation were not verified on hardware after the native rewrite. Both build, and the logic is covered by checks.
- The native app doesn't yet include the 1.1 work from the old web version (see the roadmap).

## Roadmap and ideas

- "Same as last time": start a set from your previous numbers for that exercise (built for the web version, not yet ported).
- A larger exercise library with illustrations.
- iPad and landscape layouts.
- Optional Apple Health export of workouts.
- iCloud sync between iPhone and Mac, opt-in.

Starter tasks with file pointers are in [docs/GOOD_FIRST_ISSUES.md](docs/GOOD_FIRST_ISSUES.md).

## Contributing

See [CONTRIBUTING.md](CONTRIBUTING.md). In short: open an issue for anything large, keep pull requests focused, and run `./mac/verify.sh` and `./ios/verify.sh` before you push. Please follow the [Code of Conduct](CODE_OF_CONDUCT.md). Security reports go through [SECURITY.md](SECURITY.md).

## License

[MIT](LICENSE) © 2026 Parth Mudgal

---

<div align="center">

Part of **[Open Workshop](https://parthmudgal.com/open)**: free apps by Parth Mudgal

[localvoice](https://github.com/Parthmudgal15105/localvoice) ·
[loopstudio](https://github.com/Parthmudgal15105/loopstudio) ·
[contextgatherer](https://github.com/Parthmudgal15105/contextgatherer) ·
[localjudge](https://github.com/Parthmudgal15105/localjudge) ·
[gym](https://github.com/Parthmudgal15105/gym) ·
[threadmark](https://github.com/Parthmudgal15105/threadmark) ·
[focus](https://github.com/Parthmudgal15105/focus) ·
[closer](https://github.com/Parthmudgal15105/closer) ·
[appcycle](https://github.com/Parthmudgal15105/appcycle)

</div>
