// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import Foundation

enum AscentTests {
    static func run(_ suite: TestSuite) throws {
        let root = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
        defer { try? FileManager.default.removeItem(at: root) }
        func read(_ name: String) throws -> AscentRoadmap {
            try AscentRoadmapLoader.load(data: Data(contentsOf: URL(fileURLWithPath: "Resources/\(name).json")))
        }
        let seed = try read("AscentCurriculumV2")
        let db = AscentStore(root: root, seed: seed)
        let days = seed.days
        let briefs = days.flatMap { day in day.subtasks.indices.map { AscentBrief(day: day, slot: $0) } }
        suite.expect(Set(briefs.prefix(28).map(\.objective)).count == 28, "Each first-week task has a distinct objective")
        suite.expect(briefs.allSatisfy { !$0.practice.isEmpty && !$0.questions.isEmpty },
                     "Practice and self-check content for every task")
        suite.expect(
            briefs.count == 896
                && briefs.allSatisfy {
                    !$0.objective.isEmpty && !$0.sources.isEmpty && !$0.criteria.isEmpty && !$0.sourceFocus.isEmpty
                }, "All tasks have a brief, source and criteria")
        suite.expect(
            briefs[1].sources.first?.kind == "Reference" && !briefs[1].objective.contains("245")
                && briefs[1].expected?.contains("245") == true, "Arithmetic practice hides results")
        suite.expect(briefs.filter { $0.week > 24 }.allSatisfy { $0.hints.isEmpty }, "Independent work limits hints")
        var study = AscentPlan()
        study.reflections = [briefs[0].task.id: AscentReflection(challenge: "input", discovery: "types")]
        study.rate(days[0].id, .independent, today: 0)
        for task in days[0].subtasks { study.toggle(days[0], task.id, today: 0) }
        let saved = try db.decode(JSONEncoder.ascent.encode(study))
        suite.expect(
            saved.reflections?[briefs[0].task.id]?.discovery == "types" && saved.reviews[days[0].id] == 14,
            "Reflections and confidence survive completion and export")
        suite.expect(Set(days.map(\.example)).count == 224, "Distinct worked examples")
        let ids = Set(days.flatMap(\.subtasks).map(\.id))
        suite.expect(
            seed.weeks.count == 32 && Set(days.map(\.date)).count == 224 && ids.count == 896, "Ascent seed identity")
        suite.expect(days[0].subtasks.map(\.estimatedMinutes) == [30, 20, 30, 10], "Day one")
        suite.expect(
            seed.weeks.allSatisfy { $0.sessions.flatMap(\.subtasks).reduce(0) { $0 + $1.estimatedMinutes } == 1290 },
            "41,280 minutes")
        let topics = Set(seed.library?.map(\.topic) ?? [])
        suite.expect(
            topics.count == 21 && seed.weeks.allSatisfy { Set($0.libraryTopics ?? []).isSubset(of: topics) },
            "Provider pairs")
        suite.expect(
            days.allSatisfy {
                !$0.materials.isEmpty
                    && seed.materials($0.dayIndex).contains { $0.kind == "DSA" || $0.url == "https://leetcode.com/" }
            }, "Daily resources")
        let old = try read("AscentRoadmap")
        var user = AscentUserData(roadmap: old)
        let first = old.days[0].subtasks[0].id
        user.notes[first] = "saved"
        user.completedTaskIDs = Set(old.days[0].subtasks.map(\.id) + [old.days[1].subtasks[0].id])
        try FileManager.default.createDirectory(at: root, withIntermediateDirectories: true)
        try JSONEncoder.ascent.encode(user).write(to: db.file)
        var plan = try db.load()
        suite.expect(
            Set(old.days.flatMap(\.subtasks).map(\.id)).isSubset(of: ids) && plan.completedTaskIDs.count == 5
                && plan.notes[first] == "saved", "Legacy IDs and partial migration")
        let again = try db.decode(JSONEncoder.ascent.encode(plan))
        suite.expect(again.completedTaskIDs == plan.completedTaskIDs, "Idempotent import")
        try db.save(plan)
        try Data("broken".utf8).write(to: db.file)
        let restored = try db.load()
        suite.expect(restored.notes[first] == "saved" && (try? db.decode(Data())) == nil, "Corrupt progress recovery")
        plan.targets = Array(repeating: 10, count: 7)
        let blocks = plan.schedule(days, today: 60)
        suite.expect(
            blocks.first?.day == 60 && blocks.allSatisfy { $0.minutes <= 10 }, "Missed work split within capacity")
        suite.expect(
            (0...365).allSatisfy { StudyDay.index(StudyDay.date($0 + 1).addingTimeInterval(-1)) == $0 },
            "Local midnight across DST")
        let start = StudyDay.start
        let session = AscentFocusSession(
            id: UUID(), taskID: first, startedAt: start, accumulatedSeconds: 0, isCompleted: false)
        var clock = AscentClock(session: session, duration: 120, deadline: start.addingTimeInterval(120), rest: false)
        clock.pause(start.addingTimeInterval(31))
        plan.clock = clock
        let resumed = try db.decode(JSONEncoder.ascent.encode(plan))
        suite.expect(resumed.clock?.remaining(StudyDay.date(1)) == 89, "Paused focus survives relaunch")
        var invalid = plan
        invalid.focusSessions = [session, session]
        let duplicate = try JSONEncoder.ascent.encode(invalid)
        suite.expect((try? db.decode(duplicate)) == nil, "Duplicate history IDs rejected")
        var review = AscentPlan()
        for day in days.prefix(8) { review.rate(day.id, .revisit, today: 0) }
        let due = review.due(1)
        for id in due { review.rate(id, .confident, today: 1) }
        suite.expect(
            due.count == 4 && review.due(1).isEmpty && review.due(2).count == 4, "Review budget persists across ratings"
        )
        review.changeMode("Holiday", today: 3)
        suite.expect(
            review.schedule(days, today: 3).isEmpty && review.due(3).isEmpty, "Holiday pauses review and study")
        review.changeMode("Adaptive", today: 5)
        review.toggle(days[0], first, today: 2)
        suite.expect(review.streak(6) == 1, "Pause days do not break streaks")
    }
}
