// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

enum AscentConfidence: String, Codable, CaseIterable, Sendable {
    case revisit, difficult, confident, independent
}

struct AscentRevisionItem: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let taskID: UUID
    var dueDate: Date
    var intervalDays: Int
    var confidence: AscentConfidence?
    var completedCount: Int
}

enum AscentRevisionEngine {
    static let intervals = [1, 3, 7, 14, 30]

    static func nextInterval(after confidence: AscentConfidence, current: Int) -> Int {
        let initial = AscentConfidence.allCases.firstIndex(of: confidence) ?? 0
        guard current > 0, initial > 1 else { return intervals[initial] }
        return intervals[min(4, max(initial, (intervals.firstIndex(of: current) ?? 0) + 1))]
    }
}
