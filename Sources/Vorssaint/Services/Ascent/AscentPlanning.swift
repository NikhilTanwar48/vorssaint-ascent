// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import Foundation

struct AscentProject: Codable {
    let name, weeks, tools: String
    let milestones: [String]
    var done = Set<String>()
    var notes = "", repo = "", directory = ""
    static let defaults = [
        Self(
            name: "Personal Finance Analytics", weeks: "1–4", tools: "Python, Pandas, Streamlit",
            milestones: ["Budget CLI", "Validated ledger", "Savings dashboard"]),
        Self(
            name: "Formula 1 Data Engineering", weeks: "5–7", tools: "PostgreSQL, FastAPI",
            milestones: ["Race schema", "Repeatable import", "Standings API"]),
        Self(
            name: "Automotive Predictive Maintenance", weeks: "11–14", tools: "scikit-learn",
            milestones: ["Sensor audit", "Failure baseline", "Held-out evaluation"]),
        Self(
            name: "Bilingual Complaint Classifier", weeks: "17", tools: "TF-IDF, Transformers",
            milestones: ["English baseline", "German error analysis"]),
        Self(
            name: "Job Description Analyzer", weeks: "19–20", tools: "Pydantic, LLMs",
            milestones: ["Skills schema", "Evidence matching", "Latency report"]),
        Self(
            name: "University Knowledge Assistant", weeks: "21–28", tools: "pgvector, LangGraph, MCP",
            milestones: ["Module retrieval", "Cited answers", "Semester planner", "Permission tests"]),
        Self(
            name: "AutoMind", weeks: "29–31", tools: "Docker, AWS, GitHub Actions",
            milestones: ["Containerised retrieval", "Deployment rehearsal", "Rollback demo"]),
    ]
}

enum StudyDay {
    static var calendar: Calendar {
        var c = Calendar(identifier: .gregorian)
        c.timeZone = .current
        return c
    }
    static var start: Date { calendar.date(from: DateComponents(year: 2027, month: 1, day: 4))! }
    static func date(_ i: Int) -> Date { calendar.date(byAdding: .day, value: i, to: start)! }
    static func index(_ date: Date = .now) -> Int {
        calendar.dateComponents([.day], from: start, to: calendar.startOfDay(for: date)).day ?? 0
    }
    static func weekday(_ i: Int) -> Int { (i % 7 + 7) % 7 }
}

struct AscentPlan: Codable {
    var reflections: [UUID: AscentReflection]?
    var studyFolders: [Int: String]?
    var schemaVersion = 3
    var completedTaskIDs = Set<UUID>(), skippedTaskIDs = Set<UUID>()
    var notes = [UUID: String](), edits = [UUID: String]()
    var minutes = [UUID: Int]()
    var focusSessions = [AscentFocusSession]()
    var pausedDays = Set<String>()
    var completedOn = [UUID: Int](), postponed = [UUID: Int]()
    var pauseStart: Int?
    var mode = "Adaptive"
    var targets = [90, 240, 240, 150, 120, 270, 180]
    var reviews = [UUID: Int](), intervals = [UUID: Int]()
    var reviewedOn: [UUID: Int]?
    var ratings = [UUID: AscentConfidence]()
    var bookmarks = Set<String>()
    var projects = AscentProject.defaults
    var clock: AscentClock?
    var focus = 25, rest = 5
    var sound = false, notify = false
    var legacy: Data?
    var paused: Bool { pauseStart != nil }
    mutating func changeMode(_ value: String, today: Int) {
        if let start = pauseStart, start <= today {
            for i in start...today { pausedDays.insert(String(i)) }
        }
        mode = value
        pauseStart = ["Holiday", "Paused"].contains(value) ? today : nil
    }
    func capacity(_ day: Int) -> Int { targets[StudyDay.weekday(day)] / (mode == "Exams" ? 2 : 1) }
    func due(_ today: Int) -> [UUID] {
        if paused { return [] }
        let spent = reviewedOn?.values.filter { $0 == today }.count ?? 0
        let available = max(0, min(4, capacity(today) / 10) - spent)
        return reviews.filter { $0.value <= today }.sorted {
            $0.value == $1.value ? $0.key.uuidString < $1.key.uuidString : $0.value < $1.value
        }.prefix(available).map(\.key)
    }
    mutating func rate(_ id: UUID, _ value: AscentConfidence, today: Int) {
        if let due = reviews[id], due <= today {
            if reviewedOn == nil { reviewedOn = [:] }
            reviewedOn?[id] = today
        }
        let interval = AscentRevisionEngine.nextInterval(after: value, current: intervals[id] ?? 0)
        intervals[id] = interval
        reviews[id] = today + interval
        ratings[id] = value
    }
    mutating func toggle(_ day: AscentDailySession, _ id: UUID, today: Int) {
        if completedTaskIDs.remove(id) != nil {
            completedOn[id] = nil
            reviews[day.id] = nil
            intervals[day.id] = nil
        } else {
            skippedTaskIDs.remove(id)
            completedTaskIDs.insert(id)
            completedOn[id] = today
            if reviews[day.id] == nil && day.subtasks.allSatisfy({ completedTaskIDs.contains($0.id) }) {
                rate(day.id, ratings[day.id] ?? .revisit, today: today)
            }
        }
    }
    func streak(_ today: Int) -> Int {
        let days = Set(completedOn.values)
        var i = min(today, pauseStart ?? today)
        var n = 0
        if !days.contains(i) { i -= 1 }
        while days.contains(i) || pausedDays.contains(String(i)) {
            if days.contains(i) { n += 1 }
            i -= 1
        }
        return n
    }
    struct Block {
        let day, lesson: Int
        let task: AscentTask
        let minutes: Int
    }
    func schedule(_ days: [AscentDailySession], today: Int) -> [Block] {
        guard !paused else { return [] }
        var cursor = max(0, today)
        var result = [Block]()
        let spent = reviewedOn?.values.filter { $0 == today }.count ?? 0
        let completed = days.flatMap(\.subtasks).filter { completedOn[$0.id] == today }.reduce(0) {
            $0 + $1.estimatedMinutes
        }
        var left = max(0, capacity(cursor) - (spent + due(today).count) * 5 - completed)
        for d in days {
            for t in d.subtasks where !completedTaskIDs.contains(t.id) && !skippedTaskIDs.contains(t.id) {
                var work = t.estimatedMinutes
                let earliest = postponed[t.id] ?? 0
                if mode == "Strict" {
                    result.append(Block(day: max(earliest, d.dayIndex), lesson: d.dayIndex, task: t, minutes: work))
                    continue
                }
                if earliest > cursor {
                    cursor = earliest
                    left = capacity(cursor)
                }
                while work > 0 {
                    if left == 0 {
                        cursor += 1
                        left = capacity(cursor)
                    }
                    let part = min(left, work)
                    result.append(Block(day: cursor, lesson: d.dayIndex, task: t, minutes: part))
                    left -= part
                    work -= part
                }
            }
        }
        return result
    }
}
