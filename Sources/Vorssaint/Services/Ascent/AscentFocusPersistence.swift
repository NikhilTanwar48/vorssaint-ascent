// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import Foundation

struct AscentClock: Codable, Equatable {
    var session: AscentFocusSession
    var duration: Double
    var deadline: Date?
    var rest: Bool
    func remaining(_ now: Date) -> Double {
        let left = duration - session.accumulatedSeconds
        return max(0, min(left, deadline?.timeIntervalSince(now) ?? left))
    }
    mutating func pause(_ now: Date) {
        session.accumulatedSeconds = duration - remaining(now)
        deadline = nil
    }
}
