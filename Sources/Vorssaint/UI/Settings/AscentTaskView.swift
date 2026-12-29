// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import SwiftUI

struct AscentTaskView: View {
    @ObservedObject var m: AscentService
    let brief: AscentBrief
    @State private var tab = "Learn"
    @State private var hints = 0
    @State private var folderError: String?
    private var id: UUID { brief.task.id }
    private var reflection: Binding<AscentReflection> {
        Binding(
            get: { m.plan.reflections?[id] ?? AscentReflection() },
            set: { value in
                var entries = m.plan.reflections ?? [:]
                entries[id] = value
                m.plan.reflections = entries
            })
    }
    private var folder: String {
        if let i = brief.projectIndex, m.plan.projects.indices.contains(i) {
            return m.plan.projects[i].directory
        }
        return m.plan.studyFolders?[brief.week] ?? ""
    }
    private func chooseFolder() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.prompt = "Use study folder"
        guard panel.runModal() == .OK, let path = panel.url?.path else { return }
        if let i = brief.projectIndex, m.plan.projects.indices.contains(i) {
            m.plan.projects[i].directory = path
        } else {
            var folders = m.plan.studyFolders ?? [:]
            folders[brief.week] = path
            m.plan.studyFolders = folders
        }
        folderError = nil
    }
    private func launch(code: Bool) {
        if folder.isEmpty { chooseFolder() }
        guard !folder.isEmpty else { return }
        let url = URL(fileURLWithPath: (folder as NSString).expandingTildeInPath)
        guard (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true else {
            folderError = "Choose an existing project directory."
            return
        }
        folderError = nil
        if !code {
            NSWorkspace.shared.activateFileViewerSelecting([url])
            return
        }
        guard let app = NSWorkspace.shared.urlForApplication(withBundleIdentifier: "com.microsoft.VSCode") else {
            folderError = "VS Code is unavailable. Open the folder in your preferred editor."
            return
        }
        NSWorkspace.shared.open([url], withApplicationAt: app, configuration: .init()) { _, error in
            if let error { DispatchQueue.main.async { folderError = error.localizedDescription } }
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 15) {
            Button("‹ Day \(brief.day.dayIndex + 1) · \(brief.day.title)") {
                m.lessonTab = "Overview"
                m.section = "My lesson"
            }.buttonStyle(.link)
            Text("\(brief.phase.uppercased())  /  \(brief.role.uppercased())  ·  \(brief.task.estimatedMinutes) MIN")
                .font(.caption.bold()).tracking(1).foregroundStyle(Color.ice)
            Text(brief.title).font(.title2.bold())
            Picker("Task section", selection: $tab) {
                ForEach(["Learn", "Resources", "Practice", "Self-check"], id: \.self) { Text($0) }
            }.pickerStyle(.segmented).labelsHidden()
            switch tab {
            case "Learn":
                Text("Learning objectives").font(.headline)
                Text(brief.objective).fixedSize(horizontal: false, vertical: true).textSelection(.enabled)
                Text(brief.sourceFocus).foregroundStyle(Color.ice)
                AscentLinks(model: m, rows: brief.sources)
                Text("Questions to investigate").font(.headline)
                ForEach(brief.questions, id: \.self) { Text("• " + $0) }
                Button("Practice →") { tab = "Practice" }
            case "Resources":
                sources
            case "Practice":
                practice
            default:
                assessment
            }
            Divider()
            workspace
            TextField(
                "Task notes", text: Binding(get: { m.plan.notes[id] ?? "" }, set: { m.plan.notes[id] = $0 }),
                axis: .vertical)
        }.textFieldStyle(.roundedBorder)
            .onAppear { if m.section == "Coding practice" { tab = "Practice" } }
    }
    @ViewBuilder private var practice: some View {
        Text(brief.slot == 2 ? "Project brief" : "Independent challenge").font(.headline)
        Text(brief.practice).textSelection(.enabled)
        if brief.day.dayIndex == 0 && brief.slot == 1 {
            Text("Constraints: accept decimal inputs, avoid hardcoded answers and clearly label each result.")
        }
        if brief.slot == 2, let i = brief.projectIndex, m.plan.projects.indices.contains(i) {
            Text(m.plan.projects[i].name + " · " + m.plan.projects[i].tools).foregroundStyle(Color.ice)
        }
        Text("Acceptance criteria").font(.headline)
        ForEach(brief.criteria, id: \.self) { Text("• " + $0) }
        if hints < brief.hints.count {
            Button("Reveal hint \(hints+1)") { hints += 1 }
        }
        ForEach(brief.hints.prefix(hints), id: \.self) { Text($0).foregroundStyle(Color.ice) }
        if let result = brief.expected {
            DisclosureGroup(brief.resultLabel) {
                Text(result).padding(.vertical, 6)
            }
        }
        Button("Self-check →") { tab = "Self-check" }
    }
    @ViewBuilder private var assessment: some View {
        Text("Self-check").font(.headline)
        ForEach(brief.criteria, id: \.self) { criterion in
            Toggle(
                criterion,
                isOn: Binding(
                    get: { reflection.wrappedValue.checks.contains(criterion) },
                    set: { on in
                        var record = reflection.wrappedValue
                        if on { record.checks.insert(criterion) } else { record.checks.remove(criterion) }
                        reflection.wrappedValue = record
                    })
            ).toggleStyle(.checkbox)
        }
        Text("Questions for reflection").font(.headline)
        ForEach(brief.questions, id: \.self) { Text($0) }
        TextField("What did you struggle with?", text: reflection.challenge, axis: .vertical)
        TextField("What did you discover independently?", text: reflection.discovery, axis: .vertical)
        Text("Confidence · schedules review of this lesson").font(.headline)
        AscentRatings(model: m, id: brief.day.id)
        if let due = m.plan.reviews[brief.day.id] {
            Text("Next review: " + StudyDay.date(due).formatted(date: .long, time: .omitted))
        }
        HStack {
            Button(m.plan.completedTaskIDs.contains(id) ? "Undo completion" : "Mark complete") {
                m.plan.toggle(brief.day, id, today: StudyDay.index())
            }.buttonStyle(.borderedProminent)
            if brief.slot < 3 {
                Button("Next task ›") {
                    m.openTask(brief.day.subtasks[brief.slot + 1].id, in: brief.day)
                }
            }
        }
    }
    private var sources: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Source focus").font(.headline)
            Text(brief.sourceFocus)
            AscentLinks(model: m, rows: brief.sources)
            let primary = Set(brief.sources.map(\.url))
            let others = m.roadmap?.materials(brief.day.dayIndex).filter { !primary.contains($0.url) } ?? []
            DisclosureGroup("Alternative resources") {
                AscentLinks(model: m, rows: others.filter { $0.kind != "Hindi" })
            }
            if others.contains(where: { $0.kind == "Hindi" }) {
                DisclosureGroup("Hindi explanation") {
                    AscentLinks(model: m, rows: others.filter { $0.kind == "Hindi" })
                }
            }
        }.padding(10).ascentGlass()
    }
    private var workspace: some View {
        VStack(alignment: .leading, spacing: 8) {
            if !folder.isEmpty { Text(folder).font(.caption).lineLimit(1).truncationMode(.middle) }
            HStack {
                Button(folder.isEmpty ? "Choose folder" : "Change folder") { chooseFolder() }
                if !folder.isEmpty { Button("Finder") { launch(code: false) } }
                Button("Open in VS Code ↗") { launch(code: true) }
            }
            if let folderError { Text(folderError).foregroundStyle(.orange) }
            if let clock = m.plan.clock {
                HStack {
                    Text(clock.rest ? "Break" : clock.session.taskID == id ? "Focus" : "Other task")
                    AscentTime(clock: clock)
                    Button(clock.deadline == nil ? "Resume" : "Pause") {
                        clock.deadline == nil ? m.resume() : m.pause()
                    }
                    Button("End") { m.finish() }
                }
            } else {
                Button("Start focus · \(m.plan.focus)m") {
                    m.chosen = id
                    m.start()
                }
            }
        }
    }
}
