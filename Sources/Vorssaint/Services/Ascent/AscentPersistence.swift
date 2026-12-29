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

struct AscentStore {
    let root: URL
    let seed: AscentRoadmap
    var file: URL { root.appendingPathComponent("progress.json") }
    var backup: URL { root.appendingPathComponent("progress.backup.json") }
    static var support: URL { FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0] }
    static var sharedRoot: URL { support.appendingPathComponent("Vorssaint/Ascent") }
    static func bundled() throws -> Self {
        let root =
            Bundle.main.bundleIdentifier == "com.vorssaint.utils"
            ? sharedRoot : support.appendingPathComponent("com.vorssaint.utils.dev/Ascent")
        let seed = try AscentRoadmapLoader.bundled()
        guard seed.weeks.count == 32, seed.weeks.allSatisfy({ $0.sessions.count == 7 }),
            Set(seed.days.flatMap(\.subtasks).map(\.id)).count == 896
        else { throw AscentPersistenceError.invalidRoadmap }
        return Self(root: root, seed: seed)
    }
    func decode(_ raw: Data) throws -> AscentPlan {
        struct Header: Decodable { let schemaVersion: Int }
        let decoder = JSONDecoder.ascent
        let version = try decoder.decode(Header.self, from: raw).schemaVersion
        let bad = AscentPersistenceError.invalidRoadmap
        if version == 3 {
            let p = try decoder.decode(AscentPlan.self, from: raw)
            let tasks = Set(seed.days.flatMap(\.subtasks).map(\.id))
            let lessons = Set(seed.days.map(\.id))
            guard p.completedTaskIDs.union(p.skippedTaskIDs).isSubset(of: tasks),
                Set(p.reviews.keys).isSubset(of: lessons),
                p.reviews.values.allSatisfy({ (-100000...100000).contains($0) }),
                Set(p.completedOn.keys).isSubset(of: p.completedTaskIDs),
                Set(p.projects.map(\.name)).count == p.projects.count,
                ["Adaptive", "Strict", "Paused", "Holiday", "Exams"].contains(p.mode)
            else { throw bad }
            guard p.targets.count == 7, p.targets.allSatisfy({ (10...1440).contains($0) }),
                p.minutes.values.allSatisfy({ (1...1440).contains($0) }),
                p.postponed.values.allSatisfy({ (0...100000).contains($0) }),
                (p.pauseStart ?? 0) >= -100000, (1...240).contains(p.focus), (1...240).contains(p.rest),
                Set(p.focusSessions.map(\.id)).count == p.focusSessions.count,
                p.focusSessions.allSatisfy({ (0...864000).contains($0.accumulatedSeconds) }),
                p.completedTaskIDs.isDisjoint(with: p.skippedTaskIDs)
            else { throw bad }
            if let c = p.clock {
                guard (1...86400).contains(c.duration), (0...c.duration).contains(c.session.accumulatedSeconds) else {
                    throw bad
                }
            }
            return p
        }
        guard version == 1 || version == 2 else { throw AscentPersistenceError.unsupportedSchema }
        let old = try decoder.decode(AscentUserData.self, from: raw)
        guard old.roadmap.id == seed.id, old.roadmap.days.count == 224 else { throw bad }
        var p = AscentPlan()
        p.legacy = raw
        p.notes = old.notes
        p.skippedTaskIDs = old.skippedTaskIDs
        p.focusSessions = old.focusSessions
        p.completedTaskIDs = old.completedTaskIDs.subtracting(old.skippedTaskIDs)
        for key in old.pausedDays {
            let parts = key.split(separator: "-").compactMap { Int($0) }
            if parts.count == 3,
                let date = StudyDay.calendar.date(from: DateComponents(year: parts[0], month: parts[1], day: parts[2]))
            {
                p.pausedDays.insert(String(StudyDay.index(date)))
            }
        }
        let labels = [
            "Concept learning and notes", "Guided coding practice", "Practical implementation and reflection",
        ]
        for (d, s) in zip(old.roadmap.days, seed.days) {
            guard d.id == s.id, d.dayIndex == s.dayIndex, (3...4).contains(d.subtasks.count) else { throw bad }
            let ids = Set(d.subtasks.map(\.id))
            let expected = Set(s.subtasks.map(\.id))
            // An interim build accidentally wrote the last legacy ID twice.
            guard ids.isSubset(of: expected), ids.count == d.subtasks.count || (version == 2 && ids.count == 3) else {
                throw bad
            }
            if !d.title.hasSuffix("— Day \(d.dayIndex % 7 + 1)"), d.title != s.title { p.edits[s.id] = d.title }
            for (i, t) in d.subtasks.enumerated() {
                if let note = t.notes, p.notes[t.id] == nil { p.notes[t.id] = note }
                if d.subtasks.count == 3 {
                    if t.title != labels[i] { p.edits[t.id] = t.title }
                    if t.estimatedMinutes != [30, 45, 45][i] { p.minutes[t.id] = t.estimatedMinutes }
                    if t.isCompleted && !p.skippedTaskIDs.contains(t.id) { p.completedTaskIDs.insert(t.id) }
                } else if t.title != s.subtasks[i].title {
                    p.edits[t.id] = t.title
                }
            }
            if ids.count == 3 && ids.isSubset(of: p.completedTaskIDs) {
                p.completedTaskIDs.formUnion(expected.subtracting(p.skippedTaskIDs))
            }
        }
        return try decode(JSONEncoder.ascent.encode(p))
    }
    func load() throws -> AscentPlan {
        let fm = FileManager.default
        if !fm.fileExists(atPath: file.path) {
            return fm.fileExists(atPath: backup.path) ? try decode(Data(contentsOf: backup)) : AscentPlan()
        }
        let raw = try Data(contentsOf: file)
        let plan: AscentPlan
        do {
            plan = try decode(raw)
        } catch AscentPersistenceError.unsupportedSchema { throw AscentPersistenceError.unsupportedSchema } catch {
            let recovered = try decode(Data(contentsOf: backup))
            try raw.write(to: root.appendingPathComponent("damaged-\(UUID()).json"), options: .atomic)
            try JSONEncoder.ascent.encode(recovered).write(to: file, options: .atomic)
            return recovered
        }
        if plan.legacy == raw { try save(plan) }
        return plan
    }
    func save(_ p: AscentPlan) throws {
        try FileManager.default.createDirectory(
            at: root, withIntermediateDirectories: true, attributes: [.posixPermissions: 0o700])
        let bytes = try JSONEncoder.ascent.encode(p)
        if FileManager.default.fileExists(atPath: file.path) {
            try Data(contentsOf: file).write(to: backup, options: .atomic)
        }
        try bytes.write(to: file, options: .atomic)
    }
    func roadmap(_ p: AscentPlan) -> AscentRoadmap {
        var r = seed
        for w in r.weeks.indices {
            for i in r.weeks[w].sessions.indices {
                var d = r.weeks[w].sessions[i]
                d.title = p.edits[d.id] ?? d.title
                for j in d.subtasks.indices {
                    let t = d.subtasks[j]
                    d.subtasks[j].title = p.edits[t.id] ?? t.title
                    d.subtasks[j].estimatedMinutes = p.minutes[t.id] ?? t.estimatedMinutes
                }
                r.weeks[w].sessions[i] = d
            }
        }
        return r
    }
}
