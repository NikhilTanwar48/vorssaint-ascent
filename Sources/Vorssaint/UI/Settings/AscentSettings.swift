// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import Charts
import SwiftUI
import UserNotifications

@MainActor
final class AscentWindow: NSObject, NSWindowDelegate {
    static let shared = AscentWindow()
    private var window: NSWindow?
    private var retained = false

    func windowWillClose(_ notification: Notification) {
        if retained {
            retained = false
            WindowActivationPolicy.release()
        }
    }

    func showTask(_ id: UUID, in day: AscentDailySession) {
        AscentService.shared.openTask(id, in: day)
        present()
    }

    func show(section: String = "Overview", tab: String = "Overview") {
        let model = AscentService.shared
        model.section = section
        if section == "My lesson" { model.lessonTab = tab }
        present()
    }

    private func present() {
        if window == nil {
            let panel = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 1040, height: 740),
                styleMask: [.titled, .closable, .miniaturizable, .resizable],
                backing: .buffered, defer: false)
            panel.title = "Ascent"
            panel.delegate = self
            panel.isReleasedWhenClosed = false
            panel.collectionBehavior = [.fullScreenPrimary]
            panel.appearance = NSAppearance(named: .darkAqua)
            panel.contentMinSize = NSSize(width: 760, height: 520)
            let host = NSHostingView(rootView: AscentWorkspace())
            host.sizingOptions = []
            panel.contentView = host
            if !panel.setFrameUsingName("AscentWorkspace") { panel.center() }
            panel.setFrameAutosaveName("AscentWorkspace")
            window = panel
        }
        if !retained {
            WindowActivationPolicy.retain()
            retained = true
        }
        if window?.isMiniaturized == true { window?.deminiaturize(nil) }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

private struct AscentWorkspace: View {
    @AppStorage(DefaultsKey.ascentEnabled) private var enabled = false
    @ObservedObject private var m = AscentService.shared
    private let sections = [
        "Overview", "My lesson", "Roadmap", "Library", "Projects", "Revision", "Coding practice", "Interview prep",
        "Statistics", "Focus history", "Settings",
    ]
    private var today: Int { StudyDay.index() }
    var body: some View {
        HStack(alignment: .top, spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 8) {
                    Label("Ascent", systemImage: "mountain.2.fill").font(.title2).padding(8)
                    ForEach(sections, id: \.self) { name in
                        Button {
                            if name == "My lesson" { m.lessonTab = "Overview" }
                            m.section = name
                        } label: {
                            Text(name).padding(8).frame(maxWidth: .infinity, alignment: .leading).background(
                                m.section == name ? Color.ice.opacity(0.2) : .clear,
                                in: RoundedRectangle(cornerRadius: 9))
                        }.buttonStyle(.plain)
                    }
                }.padding(10)
            }.frame(width: 174).ascentGlass()
            ScrollView {
                VStack(alignment: .leading, spacing: 14) {
                    Text(m.section).font(.largeTitle.bold())
                    if let error = m.error {
                        Text(error)
                        Button("Retry") { m.retry() }
                    }
                    if !enabled || m.section == "Settings" {
                        AscentSettings(inDashboard: true)
                    } else if let r = m.roadmap, let d = m.day {
                        page(r, d)
                    }
                }.frame(maxWidth: .infinity, alignment: .leading).padding(22)
            }.id(
                m.section == "My lesson"
                    ? "\(m.section)-\(m.index)-\(m.lessonTab)-\(m.taskID?.uuidString ?? "")" : m.section)
        }.frame(minHeight: 490).background(
            LinearGradient(
                colors: [
                    Color(red: 10 / 255, green: 14 / 255, blue: 23 / 255),
                    Color(red: 16 / 255, green: 21 / 255, blue: 31 / 255),
                ], startPoint: .top, endPoint: .bottom)
        ).environment(\.colorScheme, .dark).tint(.ice)
            .onAppear { m.syncWithPreferences() }
    }
    private func open(_ i: Int) {
        m.index = i
        m.section = "My lesson"
        m.lessonTab = "Overview"
    }
    private func row(_ d: AscentDailySession) -> some View {
        Button("Day \(d.dayIndex+1) · \(d.title) · \(m.count(d))/4") { open(d.dayIndex) }.buttonStyle(.link)
    }
    @ViewBuilder private func page(_ r: AscentRoadmap, _ d: AscentDailySession) -> some View {
        switch m.section {
        case "Roadmap":
            ForEach(0..<4, id: \.self) { phase in
                DisclosureGroup("Phase \(phase+1) · Weeks \(phase*8+1)–\(phase*8+8)") {
                    ForEach(Array(r.weeks.dropFirst(phase * 8).prefix(8))) { w in
                        DisclosureGroup("\(w.number) · " + w.title) { ForEach(w.sessions) { row($0) } }
                    }
                }
            }
        case "My lesson": lesson(r, d).id(d.id)
        case "Projects":
            ForEach($m.plan.projects, id: \.name) { $project in
                DisclosureGroup(project.name) {
                    Text("Weeks \(project.weeks) · \(project.tools)")
                    ForEach(project.milestones, id: \.self) { goal in
                        Toggle(
                            goal,
                            isOn: Binding(
                                get: { project.done.contains(goal) },
                                set: { if $0 { project.done.insert(goal) } else { project.done.remove(goal) } }))
                    }
                    TextField("Repository URL", text: $project.repo)
                    TextField("Local directory", text: $project.directory)
                    TextField("Notes", text: $project.notes, axis: .vertical)
                }.padding(12).ascentGlass()
            }
        case "Library":
            Text("Bookmarks").font(.headline)
            AscentLinks(
                model: m,
                rows: Dictionary(
                    grouping: r.days.flatMap { r.materials($0.dayIndex) }.filter { m.plan.bookmarks.contains($0.url) },
                    by: \.url
                ).compactMap { $0.value.first }.sorted { $0.title < $1.title })
            ForEach(r.library ?? [], id: \.topic) { topic in
                DisclosureGroup(topic.topic) {
                    AscentLinks(
                        model: m,
                        rows: topic.links.enumerated().map {
                            AscentMaterial(
                                kind: $0.offset == 0 ? "Primary" : "Supplementary", title: $0.element.title,
                                url: $0.element.url)
                        })
                }
            }
        case "Revision":
            AscentReviews(model: m)
            Divider()
            Text("Review schedule").font(.headline)
            ForEach(r.days.filter { m.plan.reviews[$0.id] != nil }) { item in
                row(item)
                Text(StudyDay.date(m.plan.reviews[item.id] ?? today), style: .date)
            }
        case "Focus history":
            if m.plan.focusSessions.isEmpty { Text("No recorded sessions") }
            ForEach(m.plan.focusSessions.reversed()) { s in
                Text(r.days.flatMap(\.subtasks).first { $0.id == s.taskID }?.title ?? "Focus").bold()
                Text(
                    "\(s.startedAt.formatted()) · \(Int(s.accumulatedSeconds)) seconds · \(s.isCompleted ? "Complete" : "Partial")"
                )
            }
        case "Coding practice":
            AscentTaskView(m: m, brief: AscentBrief(day: d, slot: 1)).id(d.id)
            AscentLinks(model: m, rows: r.materials(m.index).filter { $0.kind == "DSA" })
        case "Interview prep":
            Text(d.assessment ?? d.title).font(.headline)
            ForEach(d.subtasks) { task in
                Text("How would you demonstrate ‘\(task.title)’? Explain one failure case and how you would detect it.")
            }
        default:
            if m.section == "Overview" {
                Text(Date.now.formatted(date: .complete, time: .omitted))
                Text("Hello, Nikhil · Week \(m.index/7+1)").font(.title2)
                if today < 0 { Text("Preview · starts 4 January 2027") }
                VStack(alignment: .leading) {
                    Text("Continue learning").foregroundStyle(Color.ice)
                    Text(d.title).font(.title2)
                    ProgressView(value: Double(m.count(d)) / 4)
                    HStack {
                        Button("Open lesson") { open(m.index) }
                        if m.plan.clock == nil {
                            Button("Start focus") { m.start() }.disabled(m.current == nil)
                        } else if let clock = m.plan.clock {
                            AscentTime(clock: clock)
                        }
                        Button("Today") { m.today() }
                        if m.index < 223 { Button("Next lesson") { open(m.index + 1) } }
                    }
                }.padding().background(Color.ice.opacity(0.12), in: RoundedRectangle(cornerRadius: 14))
            }
            statistics(r)
            if m.section == "Overview" {
                Text("Upcoming lessons").font(.headline)
                ForEach(Array(r.days.dropFirst(m.index + 1).prefix(4))) { row($0) }
            }
        }
    }
    private func lesson(_ r: AscentRoadmap, _ d: AscentDailySession) -> some View {
        if m.lessonTab == "Task", let slot = d.subtasks.firstIndex(where: { $0.id == m.taskID }) {
            return AnyView(AscentTaskView(m: m, brief: AscentBrief(day: d, slot: slot)).id(d.subtasks[slot].id))
        }
        return AnyView(
            VStack(alignment: .leading, spacing: 12) {
                Text(d.title).font(.title2.bold())
                Picker("Lesson", selection: $m.lessonTab) {
                    ForEach(["Overview", "Materials", "Assignment", "Assessment"], id: \.self) { Text($0) }
                }.labelsHidden().pickerStyle(.segmented)
                switch m.lessonTab {
                case "Materials": AscentLinks(model: m, rows: r.materials(m.index))
                case "Assessment":
                    Text(AscentBrief(day: d, slot: 3).objective)
                    AscentRatings(model: m, id: d.id)
                case "Assignment":
                    Text(AscentBrief(day: d, slot: 2).objective)
                    Text("Independent exercise").bold()
                    Text(AscentBrief(day: d, slot: 1).objective)
                    Text("Self-check").bold()
                    Text(AscentBrief(day: d, slot: 3).objective)
                default:
                    if let previous = r.days.first(where: { $0.id == d.prerequisite }) {
                        Text("Prerequisite").bold()
                        row(previous)
                    }
                    Text(d.materials.first?.title ?? d.title).foregroundStyle(Color.ice)
                    Text("Choose a task for its brief, sources and self-check. Use the circles to record completion.")
                    AscentChecklist(model: m, day: d)
                    if m.index < 223 { Button("Next lesson") { open(m.index + 1) } }
                }
                TextField("Lesson notes", text: note(d.id), axis: .vertical)
                ForEach(d.subtasks.indices, id: \.self) { i in
                    TextField(
                        AscentBrief(day: d, slot: i).title + " · notes", text: note(d.subtasks[i].id), axis: .vertical)
                }
            })
    }
    private func note(_ id: UUID) -> Binding<String> {
        Binding(get: { m.plan.notes[id] ?? "" }, set: { m.plan.notes[id] = $0 })
    }
    @ViewBuilder private func statistics(_ r: AscentRoadmap) -> some View {
        let plan = m.plan
        let work = plan.schedule(r.days, today: today)
        let actual = Dictionary(grouping: plan.focusSessions, by: { StudyDay.index($0.startedAt) }).mapValues {
            $0.reduce(0.0) { $0 + $1.accumulatedSeconds } / 3600
        }
        let start = max(0, today - StudyDay.weekday(today))
        HStack {
            ForEach(
                [
                    "\(plan.completedTaskIDs.count)/896 tasks", "\(plan.streak(today)) day streak",
                    String(format: "%.1f h focus", locale: Locale.current, actual.values.reduce(0, +)),
                ], id: \.self
            ) { Text($0).padding(10).ascentGlass() }
        }
        Text("Weekly hours · planned vs actual").font(.headline)
        Chart {
            ForEach(0..<7, id: \.self) { i in
                BarMark(
                    x: .value("Day", StudyDay.date(start + i), unit: .day),
                    y: .value("Hours", Double(plan.capacity(start + i)) / 60)
                ).foregroundStyle(by: .value("Series", "Planned")).position(by: .value("Series", "Planned"))
                BarMark(
                    x: .value("Day", StudyDay.date(start + i), unit: .day), y: .value("Hours", actual[start + i] ?? 0)
                ).foregroundStyle(by: .value("Series", "Actual")).position(by: .value("Series", "Actual"))
            }
        }.frame(height: 145)
        Text("Activity · last 84 days").font(.headline)
        LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 3), count: 14), spacing: 3) {
            ForEach((today - 83)...today, id: \.self) { i in
                let n = plan.completedOn.values.filter { $0 == i }.count
                let hours: Double = actual[i] ?? 0
                let alpha: Double = min(1.0, 0.08 + Double(n) * 0.2 + hours / 4.0)
                RoundedRectangle(cornerRadius: 3).fill(Color.learned.opacity(alpha)).frame(height: 15).help(
                    "\(StudyDay.date(i).formatted(date:.numeric,time:.omitted)): \(n) tasks")
            }
        }
        Text("Original target · 15 August 2027")
        if let end = work.map(\.day).max() {
            Text("Projected finish · " + StudyDay.date(end).formatted(date: .long, time: .omitted))
            DisclosureGroup("Recovery plan") {
                ForEach(Array(work.prefix(20).enumerated()), id: \.offset) { _, b in
                    Text(
                        "\(StudyDay.date(b.day).formatted(date:.numeric,time:.omitted)) · \(b.task.title) · \(b.minutes)m"
                    )
                }
            }
        }
    }
}

struct AscentSettings: View {
    var inDashboard = false
    @AppStorage(DefaultsKey.ascentEnabled) private var enabled = false
    @AppStorage(DefaultsKey.ascentShowInNotch) private var visible = true
    @ObservedObject private var m = AscentService.shared
    var body: some View {
        Group {
            if inDashboard {
                preferences
            } else {
                Form {
                    Section("Ascent") {
                        Button("Open Ascent Dashboard ↗") { AscentWindow.shared.show() }.disabled(!enabled)
                        if let error = m.error {
                            Text(error)
                            Button("Retry") { m.retry() }
                        }
                        preferences
                    }
                }.formStyle(.grouped)
            }
        }
        .onAppear { m.syncWithPreferences() }
        .onChange(of: enabled) { _, _ in
            m.syncWithPreferences()
            NotchService.shared.syncWithPreferences()
        }
        .onChange(of: visible) { _, _ in NotchService.shared.syncWithPreferences() }
    }
    @ViewBuilder private var preferences: some View {
        Toggle("Enable Ascent", isOn: $enabled)
        Toggle("Show in Dynamic Island", isOn: $visible)
        if enabled && m.roadmap != nil {
            Picker(
                "Schedule",
                selection: Binding(
                    get: { m.plan.mode },
                    set: {
                        m.plan.changeMode($0, today: StudyDay.index())
                        m.today()
                    })
            ) { ForEach(["Adaptive", "Strict", "Paused", "Exams", "Holiday"], id: \.self) { Text($0) } }
            ForEach(0..<7, id: \.self) { i in
                Stepper(
                    "\(StudyDay.date(i).formatted(.dateTime.weekday(.wide))) · \(m.plan.targets[i]) min",
                    value: $m.plan.targets[i], in: 10...1440, step: 5)
            }
            Stepper("Focus · \(m.plan.focus) min", value: $m.plan.focus, in: 1...240)
            Stepper("Break · \(m.plan.rest) min", value: $m.plan.rest, in: 1...240)
            Toggle("Completion sound", isOn: $m.plan.sound)
            Toggle("Completion notification", isOn: $m.plan.notify).onChange(of: m.plan.notify) { _, on in
                if on { UNUserNotificationCenter.current().requestAuthorization(options: [.alert]) { _, _ in } }
            }
            HStack {
                Button("Export progress") { m.transfer(false) }
                Button("Import progress") { m.transfer(true) }
            }
        }
    }
}
