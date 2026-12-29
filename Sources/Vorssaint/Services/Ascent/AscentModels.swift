// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AscentRoadmap: Codable, Equatable, Sendable {
    let id: UUID
    var title: String
    let startDate: Date
    var version: Int?
    var library: [AscentLibraryTopic]?
    var weeks: [AscentWeek]
}

struct AscentWeek: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let number: Int
    var title: String
    var libraryTopics: [String]?
    var sessions: [AscentDailySession]
}

struct AscentDailySession: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let dayIndex: Int
    let date: Date
    var title: String
    var subtasks: [AscentTask]
    let assignment: String?
    let plannedMinutes: Int?
    let materials: [AscentMaterial]
    let exercise: String?
    let assessment: String?
    let prerequisite: UUID?
    let libraryTopics: [String]

    private enum CodingKeys: String, CodingKey {
        case id, dayIndex, date, title, subtasks, assignment, plannedMinutes, materials,
            exercise, assessment, prerequisite, libraryTopics
    }

    init(
        id: UUID, dayIndex: Int, date: Date, title: String, subtasks: [AscentTask],
        assignment: String? = nil, plannedMinutes: Int? = nil,
        materials: [AscentMaterial] = [], exercise: String? = nil,
        assessment: String? = nil, prerequisite: UUID? = nil,
        libraryTopics: [String] = []
    ) {
        self.id = id
        self.dayIndex = dayIndex
        self.date = date
        self.title = title
        self.subtasks = subtasks
        self.assignment = assignment
        self.plannedMinutes = plannedMinutes
        self.materials = materials
        self.exercise = exercise
        self.assessment = assessment
        self.prerequisite = prerequisite
        self.libraryTopics = libraryTopics
    }

    init(from decoder: Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        self.init(
            id: try values.decode(UUID.self, forKey: .id),
            dayIndex: try values.decode(Int.self, forKey: .dayIndex),
            date: try values.decode(Date.self, forKey: .date),
            title: try values.decode(String.self, forKey: .title),
            subtasks: try values.decode([AscentTask].self, forKey: .subtasks),
            assignment: try values.decodeIfPresent(String.self, forKey: .assignment),
            plannedMinutes: try values.decodeIfPresent(Int.self, forKey: .plannedMinutes),
            materials: try values.decodeIfPresent([AscentMaterial].self, forKey: .materials) ?? [],
            exercise: try values.decodeIfPresent(String.self, forKey: .exercise),
            assessment: try values.decodeIfPresent(String.self, forKey: .assessment),
            prerequisite: try values.decodeIfPresent(UUID.self, forKey: .prerequisite),
            libraryTopics: try values.decodeIfPresent([String].self, forKey: .libraryTopics) ?? []
        )
    }
}

struct AscentMaterial: Codable, Equatable, Identifiable, Sendable {
    var id: String { url }
    let kind: String
    var title: String
    let url: String
}

struct AscentTask: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var title: String
    var estimatedMinutes: Int
    var isCompleted: Bool
    var notes: String?
}

enum AscentRoadmapLoader {
    static func load(data: Data, decoder: JSONDecoder = .ascent) throws -> AscentRoadmap {
        try decoder.decode(AscentRoadmap.self, from: data)
    }

    static func bundled(bundle: Bundle = .main) throws -> AscentRoadmap {
        guard let url = bundle.url(forResource: "AscentCurriculumV2", withExtension: "json") else {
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
