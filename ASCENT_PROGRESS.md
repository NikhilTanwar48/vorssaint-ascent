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
- [ ] Register Ascent in Feature Hub/settings
- [ ] Add persistence, import/export and backups
- [ ] Integrate collapsed and expanded Dynamic Island surfaces
- [ ] Integrate timestamp-based focus timer
- [ ] Add adaptive scheduling, statistics, revision and project services
- [ ] Add dashboard and preferences
- [ ] Add curriculum import from AI-Track.zip
- [ ] Build, self-test and run Ascent tests

## Acceptance criteria

Ascent must be optional, offline-first and isolated from existing feature state.
Disabling it must stop its service and release timers. Roadmap progress must derive
from completed records, never elapsed dates, and imports must not erase progress.
