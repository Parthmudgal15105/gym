# Good first issues

Concrete starter tasks, each small enough for one pull request. Comment on the matching GitHub issue (or open one with this title) before you start so work isn't duplicated.

Run `./tests/native-core-check.sh`, `./mac/verify.sh` and `./ios/verify.sh` before opening the pull request.

---

## 1. Port "same as last time" sets to the native app

**Why.** The most-requested logging shortcut: when you add an exercise, start from the weights and reps you did last time instead of blank rows. It was built and tested for the old web version (1.1 branch) but never ported to the SwiftUI rewrite.

**Where.** `Shared/Core.swift` (`addDefaults`), `Shared/Model.swift` (a draft flag on a set), `Shared/ExerciseEditor.swift` / `Shared/WorkoutSheet.swift` for the UI.

**How it behaved on the web.** Find the most recent earlier session with an exercise of the same name and unit. Copy its sets as drafts that show the source date. Drafts don't count toward totals or progress until the user edits or confirms them.

**Acceptance.**
- Adding an exercise you've logged before pre-fills its sets as drafts, labelled with the source date.
- Drafts are excluded from `Core.summarize` and exercise history until confirmed.
- A check in `tests/native-core-check.swift` covers prefill, confirm, and exclusion from totals.
- Old journals without the draft flag still load (backward-compatible decoding).

## 2. Add pound (lb) units

**Why.** Weights are kilogram-only (kg, kg each, kg per side, plates, bodyweight). Many lifters use pounds.

**Where.** `Shared/Model.swift` (`enum Unit`), `Shared/Core.swift` (validation and the rule that progress only compares matching units), the unit pickers in `Shared/ExerciseEditor.swift`.

**Acceptance.**
- `lb`, `lb each` and `lb/side` can be chosen per exercise.
- Progress charts keep comparing like units only; no silent conversion.
- Existing journals decode unchanged; a check covers a journal with lb sets.

## 3. Verify and fix the Mac backup and restore panels

**Why.** Export and import use sandboxed file panels on macOS. They build, but they were never clicked through on a real Mac after the native rewrite.

**Where.** `Shared/GymApp.swift` (the "Back up your data" / "Restore a backup" actions and `fileExporter` / `fileImporter`), `mac/Gym/Gym.entitlements` (`files.user-selected.read-write`).

**Acceptance.**
- On a signed Mac build, backing up writes a valid JSON file where the user chose.
- Restoring that file round-trips the journal, keeps `journal-before-restore.json`, and shows a clear message for a bad file.
- Any fix is described in the pull request with the macOS version tested.

## 4. Turn the model checks into an XCTest target

**Why.** `tests/native-core-check.sh` compiles a script with `swiftc` and exits on the first failure. An XCTest (or Swift Testing) target gives per-test results in Xcode and CI.

**Where.** New test target in `mac/Gym.xcodeproj` (or a small Swift package that builds `Shared/Model.swift` + `Shared/Core.swift`), `tests/native-core-check.swift`, `.github/workflows/ci.yml`.

**Acceptance.**
- Every assertion in `native-core-check.swift` exists as a named test.
- `xcodebuild test` (or `swift test`) runs them unsigned, and CI runs them.

## 5. iPad layout

**Why.** The iPhone app is iPhone-only and portrait-locked (`TARGETED_DEVICE_FAMILY = 1`). The Mac layout already handles wide screens, so most of the work is reusing it.

**Where.** `ios/Gym.xcodeproj` build settings, `Shared/GymApp.swift` (the `wide` layout switch), `Shared/CalendarScreen.swift`.

**Acceptance.**
- The app runs on iPad in both orientations, with the side-by-side calendar and day panel.
- iPhone layout is unchanged.

## 6. Empty and first-run states

**Why.** A brand-new journal shows empty stats and an empty calendar with little guidance.

**Where.** `Shared/CalendarScreen.swift`, `Shared/InsightsScreen.swift`, `Shared/Components.swift`.

**Acceptance.**
- With no workouts, Calendar shows a one-line hint ("Double-click a date or press Log today") and Insights shows a friendly empty state instead of zeros.
- The states disappear after the first logged workout.

## 7. VoiceOver pass on Insights

**Why.** Calendar days have accessibility labels and actions, but the Insights charts and balance bars aren't described for VoiceOver.

**Where.** `Shared/InsightsScreen.swift`.

**Acceptance.**
- Each chart has an accessibility label summarising its data (for example "Chest: 7 workouts this month").
- Tested with VoiceOver on iPhone or Mac; notes in the pull request.

## 8. More exercises in the library

**Why.** The 1.1 web build added 29 library exercises across all seven body parts, which never reached the native app.

**Where.** The default templates and exercise names in `Shared/Core.swift`; illustration lookup in `Shared/Artwork.swift` and `Shared/Resources/`.

**Acceptance.**
- At least 3 more exercises per body part are available in suggestions.
- Exercises without artwork fall back to a neutral placeholder.
- Default templates for existing users are unchanged.
