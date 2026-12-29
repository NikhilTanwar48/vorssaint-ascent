// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import AppKit
import Combine
import UserNotifications

final class AscentService: ObservableObject {
    static let shared = AscentService()
    @Published var plan = AscentPlan() { didSet { persist() } }
    @Published private(set) var roadmap: AscentRoadmap?
    @Published var error: String?
    @Published var index = 0 {
        didSet {
            chosen = nil
            if oldValue != index { taskID = nil; lessonTab = "Overview" }
        }
    }
    @Published private(set) var taskID: UUID?
    func openTask(_ id: UUID, in day: AscentDailySession) {
        guard day.subtasks.contains(where: { $0.id == id }) else { return }
        if index != day.dayIndex { index = day.dayIndex }
        taskID = id
        chosen = id
        lessonTab = "Task"
        section = "My lesson"
    }
    @Published var chosen: UUID?
    @Published var section = "Overview"
    @Published var lessonTab = "Overview"
    @Published var page = "Today"
    private var store: AscentStore?
    private let io = DispatchQueue(label: "ascent.storage", qos: .utility)
    private var alarm: DispatchWorkItem?
    private var observers = Set<AnyCancellable>()
    private var generation = 0
    private var loading = false
    var day: AscentDailySession? { roadmap?.weeks[index / 7].sessions[index % 7] }
    var current: AscentTask? {
        guard let day else { return nil }
        return day.subtasks.first { $0.id == chosen }
            ?? day.subtasks.first { !plan.completedTaskIDs.contains($0.id) && !plan.skippedTaskIDs.contains($0.id) }
    }
    func count(_ d: AscentDailySession) -> Int { d.subtasks.filter { plan.completedTaskIDs.contains($0.id) }.count }
    func syncWithPreferences() {
        guard AppFeature.ascent.isAvailable, UserDefaults.standard.bool(forKey: DefaultsKey.ascentEnabled) else {
            stop()
            return
        }
        guard !loading, store == nil else { return }
        loading = true
        let token = generation
        io.async {
            do {
                let db = try AscentStore.bundled()
                let value = try db.load()
                let map = db.roadmap(value)
                DispatchQueue.main.async {
                    guard token == self.generation else { return }
                    self.loading = false
                    self.error = nil
                    self.plan = value
                    self.store = db
                    self.roadmap = map
                    self.today()
                    self.arm()
                    self.observeLifecycle()
                }
            } catch {
                DispatchQueue.main.async {
                    if token == self.generation {
                        self.loading = false
                        self.error = error.localizedDescription
                    }
                }
            }
        }
    }
    private func observeLifecycle() {
        let workspace = NSWorkspace.shared.notificationCenter
        for name in [
            NSWorkspace.willSleepNotification, NSWorkspace.sessionDidResignActiveNotification,
            NSWorkspace.screensDidSleepNotification, NSApplication.willTerminateNotification,
        ] {
            let center = name == NSApplication.willTerminateNotification ? NotificationCenter.default : workspace
            center.publisher(for: name).sink { [weak self] _ in
                self?.pause()
                self?.io.sync {}
            }.store(in: &self.observers)
        }
        for name in [Notification.Name.NSCalendarDayChanged, .NSSystemTimeZoneDidChange] {
            NotificationCenter.default.publisher(for: name).receive(on: DispatchQueue.main).sink { [weak self] _ in
                self?.today()
            }.store(in: &self.observers)
        }
    }
    func today() {
        guard let days = roadmap?.days else { return }
        let now = StudyDay.index()
        index =
            plan.mode == "Strict"
            ? min(223, max(0, now))
            : plan.schedule(days, today: now).first?.lesson ?? days.first(where: { count($0) < 4 })?.dayIndex ?? 223
    }
    func stop() {
        generation += 1
        loading = false
        pause()
        alarm?.cancel()
        observers.removeAll()
        store = nil
        roadmap = nil
        plan = AscentPlan()
    }
    func persist() {
        guard let store else { return }
        let snapshot = plan
        io.async {
            do { try store.save(snapshot) } catch {
                DispatchQueue.main.async { self.error = error.localizedDescription }
            }
        }
    }
    func retry() {
        error = nil
        if store == nil { syncWithPreferences() } else { persist() }
    }
    func transfer(_ importing: Bool) {
        guard let store else { return }
        let panel: NSSavePanel = importing ? NSOpenPanel() : NSSavePanel()
        panel.allowedContentTypes = [.json]
        panel.nameFieldStringValue = "Ascent-progress.json"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let snapshot = plan
        let token = generation
        io.async {
            do {
                if importing {
                    var next = try store.decode(Data(contentsOf: url))
                    next.clock?.pause(.now)
                    let map = store.roadmap(next)
                    DispatchQueue.main.async {
                        guard self.generation == token else { return }
                        let alert = NSAlert()
                        alert.messageText = "Replace Ascent progress?"
                        alert.informativeText =
                            "This file contains \(next.completedTaskIDs.count) completed tasks and \(next.focusSessions.count) focus sessions. The current progress will be archived first."
                        alert.addButton(withTitle: "Import")
                        alert.addButton(withTitle: "Cancel")
                        guard alert.runModal() == .alertFirstButtonReturn, self.generation == token else { return }
                        self.pause()
                        do {
                            let previous = try JSONEncoder.ascent.encode(self.plan)
                            try self.io.sync {
                                try FileManager.default.createDirectory(
                                    at: store.root, withIntermediateDirectories: true)
                                try previous.write(
                                    to: store.root.appendingPathComponent("before-import-\(UUID()).json"),
                                    options: .atomic)
                                try store.save(next)
                            }
                            self.store = nil
                            self.plan = next
                            self.store = store
                            self.roadmap = map
                            self.today()
                        } catch { self.error = error.localizedDescription }
                    }
                } else {
                    try JSONEncoder.ascent.encode(snapshot).write(to: url, options: .atomic)
                }
            } catch { DispatchQueue.main.async { self.error = error.localizedDescription } }
        }
    }
    func start(rest: Bool = false) {
        guard store != nil, plan.clock == nil, rest || current != nil else { return }
        let now = Date()
        let seconds = Double(rest ? plan.rest : plan.focus) * 60
        let session = AscentFocusSession(
            id: UUID(), taskID: rest ? nil : current?.id, startedAt: now, endedAt: nil, accumulatedSeconds: 0,
            isCompleted: false)
        plan.clock = AscentClock(
            session: session, duration: seconds, deadline: now.addingTimeInterval(seconds), rest: rest)
        arm()
    }
    func restart() {
        guard let c = plan.clock else { return }
        finish()
        let now = Date()
        let session = AscentFocusSession(
            id: UUID(), taskID: c.session.taskID, startedAt: now, accumulatedSeconds: 0, isCompleted: false)
        plan.clock = AscentClock(
            session: session, duration: c.duration, deadline: now.addingTimeInterval(c.duration), rest: c.rest)
        arm()
    }
    func pause() {
        guard plan.clock?.deadline != nil else { return }
        alarm?.cancel()
        plan.clock?.pause(.now)
        if plan.clock?.remaining(.now) == 0 { finish() }
    }
    func resume() {
        guard let c = plan.clock, c.deadline == nil else { return }
        plan.clock?.deadline = Date().addingTimeInterval(c.remaining(.now))
        arm()
    }
    private func arm() {
        alarm?.cancel()
        guard let deadline = plan.clock?.deadline else { return }
        if deadline <= Date() {
            finish()
            return
        }
        let work = DispatchWorkItem { [weak self] in self?.arm() }
        alarm = work
        DispatchQueue.main.asyncAfter(deadline: .now() + deadline.timeIntervalSinceNow, execute: work)
    }
    func finish() {
        guard var c = plan.clock else { return }
        alarm?.cancel()
        let now = Date()
        c.session.endedAt = min(now, c.deadline ?? now)
        c.pause(now)
        c.session.isCompleted = c.remaining(now) == 0
        var next = plan
        next.clock = nil
        if !c.rest && !next.focusSessions.contains(where: { $0.id == c.session.id }) {
            next.focusSessions.append(c.session)
        }
        plan = next
        if c.session.isCompleted {
            if plan.sound { NSSound.beep() }
            if plan.notify {
                let content = UNMutableNotificationContent()
                content.title = "Ascent"
                content.body = c.rest ? "Break complete" : "Focus complete"
                UNUserNotificationCenter.current().add(
                    .init(identifier: c.session.id.uuidString, content: content, trigger: nil))
            }
        }
    }
}
