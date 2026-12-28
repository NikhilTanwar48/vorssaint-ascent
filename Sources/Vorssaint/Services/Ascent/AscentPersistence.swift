// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AscentUserData: Codable, Equatable, Sendable {
    var schemaVersion = 1
    var roadmap: AscentRoadmap
    var completedTaskIDs: Set<UUID> = []
    var skippedTaskIDs: Set<UUID> = []
    var notes: [UUID: String] = [:]
    var focusSessions: [AscentFocusSession] = []
    var pausedDays: Set<String> = []
}

struct AscentFocusSession: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let taskID: UUID?
    let startedAt: Date
    var endedAt: Date?
    var accumulatedSeconds: TimeInterval
    var isCompleted: Bool
}

enum AscentPersistenceError: Error {
    case invalidRoadmap
    case unsupportedSchema
}

final class AscentStore {
    static let shared = AscentStore()
    private let fileURL: URL
    private let backupURL: URL
    private let encoder = JSONEncoder.ascent
    private let decoder = JSONDecoder.ascent

    private(set) var data: AscentUserData?

    init(directory: URL = FileManager.default.urls(for: .applicationSupportDirectory,
                                                    in: .userDomainMask)[0]
        .appendingPathComponent("Vorssaint/Ascent", isDirectory: true)) {
        fileURL = directory.appendingPathComponent("progress.json")
        backupURL = directory.appendingPathComponent("progress.backup.json")
    }

    func load() throws -> AscentUserData {
        if FileManager.default.fileExists(atPath: fileURL.path) {
            do {
                let loaded = try decoder.decode(AscentUserData.self, from: Data(contentsOf: fileURL))
                guard loaded.schemaVersion == 1 else { throw AscentPersistenceError.unsupportedSchema }
                data = loaded
                return loaded
            } catch {
                if FileManager.default.fileExists(atPath: backupURL.path) {
                    let recovered = try decoder.decode(AscentUserData.self, from: Data(contentsOf: backupURL))
                    data = recovered
                    return recovered
                }
                throw error
            }
        }
        let initial = AscentUserData(roadmap: try AscentRoadmapLoader.bundled())
        data = initial
        try save(initial)
        return initial
    }

    func save(_ value: AscentUserData) throws {
        guard value.roadmap.weeks.count == 32,
              value.roadmap.weeks.allSatisfy({ $0.sessions.count == 7 }) else {
            throw AscentPersistenceError.invalidRoadmap
        }
        let directory = fileURL.deletingLastPathComponent()
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
        let encoded = try encoder.encode(value)
        if FileManager.default.fileExists(atPath: fileURL.path) {
            _ = try? FileManager.default.replaceItemAt(backupURL, withItemAt: fileURL)
        }
        try encoded.write(to: fileURL, options: .atomic)
        data = value
    }

    func exportData() throws -> Data {
        guard let data else { _ = try load(); return try exportData() }
        return try encoder.encode(data)
    }

    func importData(_ rawData: Data) throws {
        let imported = try decoder.decode(AscentUserData.self, from: rawData)
        guard imported.schemaVersion == 1,
              imported.roadmap.weeks.count == 32,
              imported.roadmap.weeks.allSatisfy({ $0.sessions.count == 7 }) else {
            throw AscentPersistenceError.invalidRoadmap
        }
        try save(imported)
    }
}

enum AscentStatistics {
    static func completion(of data: AscentUserData) -> Double {
        let all = data.roadmap.weeks.flatMap(\.sessions).flatMap(\.subtasks)
        guard !all.isEmpty else { return 0 }
        return Double(all.filter { data.completedTaskIDs.contains($0.id) }.count) / Double(all.count)
    }

    static func streak(of data: AscentUserData, calendar: Calendar = .current) -> Int {
        let days = Set(data.roadmap.weeks.flatMap(\.sessions).flatMap { session in
            session.subtasks.contains { data.completedTaskIDs.contains($0.id) }
                ? [calendar.startOfDay(for: session.date)] : []
        })
        var cursor = calendar.startOfDay(for: .now)
        var count = 0
        while days.contains(cursor) || data.pausedDays.contains(Self.key(cursor, calendar: calendar)) {
            if days.contains(cursor) { count += 1 }
            cursor = calendar.date(byAdding: .day, value: -1, to: cursor)!
        }
        return count
    }

    private static func key(_ date: Date, calendar: Calendar) -> String {
        let components = calendar.dateComponents([.year, .month, .day], from: date)
        return "\(components.year!)-\(components.month!)-\(components.day!)"
    }
}

final class AscentFocusTimer {
    private(set) var session: AscentFocusSession?
    private(set) var pausedAt: Date?

    var remainingSeconds: TimeInterval {
        guard let session else { return 0 }
        let elapsed = session.accumulatedSeconds
            + (pausedAt == nil ? Date.now.timeIntervalSince(session.startedAt) : 0)
        return max(0, sessionDuration - elapsed)
    }

    private let sessionDuration: TimeInterval

    init(duration: TimeInterval) {
        sessionDuration = max(60, duration)
    }

    func start(taskID: UUID? = nil, now: Date = .now) {
        session = AscentFocusSession(id: UUID(), taskID: taskID, startedAt: now,
                                     endedAt: nil, accumulatedSeconds: 0, isCompleted: false)
        pausedAt = nil
    }

    func pause(now: Date = .now) {
        guard let session, pausedAt == nil else { return }
        self.session = Self.updated(session, accumulated: session.accumulatedSeconds
            + now.timeIntervalSince(session.startedAt))
        pausedAt = now
    }

    func resume(now: Date = .now) {
        guard let session, pausedAt != nil else { return }
        self.session = Self.updated(session, startedAt: now,
                                    accumulated: session.accumulatedSeconds)
        self.pausedAt = nil
    }

    func complete(now: Date = .now) -> AscentFocusSession? {
        guard let session else { return nil }
        var result = session
        if pausedAt == nil {
            result.accumulatedSeconds += now.timeIntervalSince(session.startedAt)
        }
        result.endedAt = now
        result.isCompleted = true
        self.session = nil
        pausedAt = nil
        return result
    }

    private static func updated(_ session: AscentFocusSession, startedAt: Date? = nil,
                                accumulated: TimeInterval) -> AscentFocusSession {
        AscentFocusSession(id: session.id, taskID: session.taskID,
                           startedAt: startedAt ?? session.startedAt, endedAt: session.endedAt,
                           accumulatedSeconds: accumulated, isCompleted: session.isCompleted)
    }
}
