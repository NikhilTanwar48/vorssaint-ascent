// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

/// Lifecycle boundary for Ascent. The service is intentionally inert until the
/// feature is available and enabled, so disabling the optional module releases
/// its resources without affecting Vorssaint's shared notch service.
final class AscentService {
    static let shared = AscentService()

    private(set) var roadmap: AscentRoadmap?
    private var isRunning = false
    private(set) var store: AscentStore?

    private init() {}

    func syncWithPreferences() {
        guard AppFeature.ascent.isAvailable,
              UserDefaults.standard.bool(forKey: DefaultsKey.ascentEnabled) else {
            stop()
            return
        }
        guard !isRunning else { return }
        roadmap = try? AscentRoadmapLoader.bundled()
        if roadmap != nil {
            store = AscentStore.shared
            _ = try? store?.load()
        }
        isRunning = roadmap != nil
    }

    func stop() {
        isRunning = false
        roadmap = nil
        store = nil
    }
}
