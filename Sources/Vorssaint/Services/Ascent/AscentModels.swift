// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AscentRoadmap: Codable, Equatable, Sendable {
    let id: UUID
    let title: String
    let startDate: Date
    let weeks: [AscentWeek]
}

struct AscentWeek: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let number: Int
    let title: String
    let sessions: [AscentDailySession]
}

struct AscentDailySession: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let dayIndex: Int
    let date: Date
    let title: String
    let subtasks: [AscentTask]
}

struct AscentTask: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let estimatedMinutes: Int
    var isCompleted: Bool
    var notes: String?
}

enum AscentRoadmapLoader {
    static func load(data: Data, decoder: JSONDecoder = .ascent) throws -> AscentRoadmap {
        try decoder.decode(AscentRoadmap.self, from: data)
    }

    static func bundled(bundle: Bundle = .main) throws -> AscentRoadmap {
        guard let url = bundle.url(forResource: "AscentRoadmap", withExtension: "json") else {
            throw CocoaError(.fileNoSuchFile)
        }
        return try load(data: Data(contentsOf: url))
    }
}

extension JSONDecoder {
    static var ascent: JSONDecoder {
        let decoder = JSONDecoder()
        decoder.dateDecodingStrategy = .iso8601
        return decoder
    }
}

extension JSONEncoder {
    static var ascent: JSONEncoder {
        let encoder = JSONEncoder()
        encoder.dateEncodingStrategy = .iso8601
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        return encoder
    }
}

enum AscentProgress {
    static func completion(of roadmap: AscentRoadmap) -> Double {
        let tasks = roadmap.weeks.flatMap(\.sessions).flatMap(\.subtasks)
        guard !tasks.isEmpty else { return 0 }
        return Double(tasks.filter(\.isCompleted).count) / Double(tasks.count)
    }

    static func weekNumber(for date: Date, startDate: Date, calendar: Calendar = .current) -> Int {
        let days = calendar.dateComponents([.day], from: calendar.startOfDay(for: startDate),
                                           to: calendar.startOfDay(for: date)).day ?? 0
        return max(1, min(32, days / 7 + 1))
    }
}
