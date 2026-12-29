# Ascent implementation checklist

## Architecture summary

Vorssaint is a native Swift/AppKit application built by `build.sh`; `Package.swift`
only supports indexing. `AppFeature` in `Core/FeatureCatalog.swift` is the
availability/feature-hub registry, `FeatureRuntime` owns lifecycle synchronization,
and `NotchService` owns the single Dynamic Island window, geometry, transitions and
priority arbitration. Existing notch modules publish state to that service rather
than creating windows. Preferences are `UserDefaults`-backed and included in the
settings backup path.

## Status

- [x] Clone official repository and create `feature/ascent`
- [x] Read README, CONTRIBUTING and build configuration
- [x] Identify feature registration, runtime lifecycle and notch ownership
- [x] Add data-driven Ascent roadmap model and bundled default roadmap
- [x] Add atomic local progress persistence, backup recovery and JSON import/export
- [x] Add timestamp-based focus timer and derived completion/streak statistics
- [x] Add usable Ascent settings dashboard with roadmap overview and export
- [x] Read and bundle approved Ascent V2 curriculum and library
- [x] Preserve approved curriculum fields and 896 task IDs
- [x] Remove unconditional idle Ascent rendering and forced compact activity
- [x] Register Ascent in Feature Hub/settings
- [x] Store schema 3 progress separately from curriculum; archive the legacy payload and back up before replacement
- [x] Integrate transient hover preview and measured expanded Dynamic Island surfaces
- [x] Add approved Today / Materials / Focus / Revision navigation with real curriculum data
- [x] Resolve day materials with approved primary and supplementary library providers
- [x] Add revision interval/confidence engine foundation
- [x] Add persisted active-focus record foundation
- [x] Add idempotent legacy three-task to approved four-task migration
- [x] Integrate initial focus controls in expanded Ascent view
- [x] Add adaptive scheduling, statistics, review queue and seven editable projects
- [x] Add dashboard and preferences inside the existing Settings window
- [x] Bundle approved JSON and library directly, with 224 offline worked examples
- [x] Build development target and run application self-test
- [x] Full suite after locale correction: 147,578 checks passed, including 70,954 notch and 2,226 feature checks. Developer install isolation passed in a temporary directory.
- [ ] Compare physical idle screenshots and verify external displays, menus, timing and accessibility on macOS

## V2 verification and handoff

### Guided discovery

Task titles, minutes and chevrons in Today and My lesson open a brief in a
reusable native Ascent window. Checkboxes and focus selection remain independent.
Vorssaint Settings hosts preferences and a dashboard shortcut. Each task has
Learn, Resources, Practice and Self-check tabs. Week 1 has 28 distinct objectives
and section links. Later briefs combine curriculum fields with daily
source keywords, weekly criteria and decreasing hints. The practice view uses
the selected day's second task. Reflections and self-checks live in progress;
confidence schedules lesson review. Project folders open externally by request.

Developer build and self-test passed, including routing all 896 task IDs.
The full suite passed (147,584 checks, including 70,960 notch checks).
Live clicks, window restoration and VS Code launch remain manual checks.
Pre-window snapshot: `../ascent-before-window.tgz`.

The bundled curriculum and provider list matched the supplied files byte for byte.
Of 142 distinct URLs, 139 returned 2xx; LeetCode, Linux Journey and OWASP
returned 403 to automated requests. They remain available from Materials.

`./build.sh --dev` stages `build/stage.noindex/Vorssaint (Developer).app`.
Launch only this bundle with `open "build/stage.noindex/Vorssaint (Developer).app"`.
Quit the Developer app to return to the installed app. Developer progress is
under `~/Library/Application Support/com.vorssaint.utils.dev/Ascent/`. Use
Settings → Ascent → Settings → Import progress to bring in a copy of an older
save. The Developer app does not read production progress automatically.

The snapshot `../ascent-before-v2-final.tgz` covers Sources/Vorssaint, Ascent
resources, tests, build.sh and this checklist before the final implementation
pass. Extract into an empty directory and compare before restoring selected
files. Keep the original untracked Swift files.

Screen capture preflight returned false. On a Mac with permission, compare
the same camera area with Ascent off, on, and on during focus. Check the
200 ms dwell, click, Escape, child menus, 500 ms exit, foreground music,
incoming alerts, lock/wake and the floating capsule on a second display.
The host supplies the outer silhouette, corner radius and gutters.

## Acceptance criteria

Ascent must be optional, offline-first and isolated from existing feature state.
Disabling it must stop its service and release timers. Roadmap progress must derive
from completed records, never elapsed dates, and imports must not erase progress.
