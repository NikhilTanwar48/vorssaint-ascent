// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import SwiftUI

struct AscentSettings: View {
    @AppStorage(DefaultsKey.ascentEnabled) private var enabled = false
    @AppStorage(DefaultsKey.ascentShowInNotch) private var showInNotch = true
    @State private var userData: AscentUserData?
    @State private var errorMessage: String?

    var body: some View {
        Form {
            Section {
                Toggle("Enable Ascent", isOn: $enabled)
                    .onChange(of: enabled) { _, _ in FeatureRuntime.shared.sync([.ascent]) }
                Toggle("Show in Dynamic Island", isOn: $showInNotch)
                if let userData {
                    let completed = AscentStatistics.completion(of: userData)
                    VStack(alignment: .leading, spacing: 8) {
                        Text("AI Engineering Roadmap").font(.headline)
                        ProgressView(value: completed)
                        Text("\(Int(completed * 100))% complete · \(userData.roadmap.weeks.count) weeks")
                            .foregroundStyle(.secondary)
                    }
                }
            } header: { Text("Ascent") }

            if let userData {
                Section("Today") {
                    let today = Calendar.current.startOfDay(for: .now)
                    if let session = userData.roadmap.weeks.flatMap(\.sessions)
                        .first(where: { Calendar.current.isDate($0.date, inSameDayAs: today) }) {
                        Text(session.title).font(.headline)
                        ForEach(session.subtasks) { task in
                            Label(task.title,
                                  systemImage: userData.completedTaskIDs.contains(task.id)
                                    ? "checkmark.circle.fill" : "circle")
                        }
                    } else {
                        Text("Your roadmap starts 4 January 2027.")
                            .foregroundStyle(.secondary)
                    }
                }
                Section("Roadmap") {
                    ForEach(userData.roadmap.weeks) { week in
                        DisclosureGroup("Week \(week.number): \(week.title)") {
                            ForEach(week.sessions) { session in
                                Text(session.title).font(.caption)
                            }
                        }
                    }
                }
                Section {
                    HStack {
                        Button("Export Progress") { export() }
                        Button("Reload") { load() }
                    }
                }
                Section("Study schedule") {
                    ForEach(AscentSchedule.defaultTargets, id: \.day) { target in
                        HStack {
                            Text(target.day)
                            Spacer()
                            Text("\(target.minutes) min")
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text("Weekly target: \(AscentSchedule.defaultTargets.reduce(0) { $0 + $1.minutes }) minutes")
                        .font(.caption).foregroundStyle(.secondary)
                }
                Section("Projects") {
                    ForEach(AscentPlanning.projects) { project in
                        VStack(alignment: .leading) {
                            Text(project.name).font(.headline)
                            Text(project.description).font(.caption).foregroundStyle(.secondary)
                        }
                    }
                }
                Section("Resources") {
                    ForEach(AscentPlanning.resources) { resource in
                        Link(destination: resource.url) {
                            Label(resource.title, systemImage: "book")
                        }
                    }
                }
            }
            if let errorMessage {
                Text(errorMessage).foregroundStyle(.red)
            }
        }
        .formStyle(.grouped)
        .navigationTitle("Ascent")
        .onAppear { load() }
    }

    private func load() {
        do { userData = try AscentStore.shared.load() }
        catch { errorMessage = error.localizedDescription }
    }

    private func export() {
        do {
            let data = try AscentStore.shared.exportData()
            let panel = NSSavePanel()
            panel.nameFieldStringValue = "Ascent-progress.json"
            panel.begin { response in
                guard response == .OK, let url = panel.url else { return }
                try? data.write(to: url, options: .atomic)
            }
        } catch { errorMessage = error.localizedDescription }
    }
}

enum AscentSchedule {
    struct Target {
        let day: String
        let minutes: Int
    }

    static let defaultTargets = [
        Target(day: "Monday", minutes: 90), Target(day: "Tuesday", minutes: 240),
        Target(day: "Wednesday", minutes: 240), Target(day: "Thursday", minutes: 150),
        Target(day: "Friday", minutes: 120), Target(day: "Saturday", minutes: 270),
        Target(day: "Sunday", minutes: 180)
    ]
}
