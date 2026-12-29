// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint
import SwiftUI

extension Color {
    static let ice = Color(red: 86 / 255, green: 214 / 255, blue: 1)
    static let learned = Color(red: 84 / 255, green: 221 / 255, blue: 176 / 255)
    static let ash = Color(red: 150 / 255, green: 158 / 255, blue: 172 / 255)
}
extension View {
    @ViewBuilder func ascentGlass() -> some View {
        let shape = RoundedRectangle(cornerRadius: 14, style: .continuous)
        #if compiler(>=6.2)
            if #available(macOS 26, *), !NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency {
                self.glassEffect(.regular, in: shape).overlay(shape.strokeBorder(.white.opacity(0.09)))
            } else {
                self.background(.thinMaterial, in: shape).overlay(shape.strokeBorder(.white.opacity(0.09)))
            }
        #else
            self.background(.thinMaterial, in: shape).overlay(shape.strokeBorder(.white.opacity(0.09)))
        #endif
    }
}
struct AscentTime: View {
    let clock: AscentClock
    var large = false
    var body: some View {
        TimelineView(.animation(minimumInterval: 1, paused: clock.deadline == nil)) { context in
            let left = clock.remaining(context.date)
            let sec = Int(ceil(left))
            VStack {
                Text(String(format: "%02d:%02d", sec / 60, sec % 60)).monospacedDigit()
                if large { ProgressView(value: 1 - left / clock.duration).tint(.ice) }
            }
        }
    }
}
struct AscentNotchStrip: View {
    @ObservedObject var service: NotchService
    @ObservedObject private var model = AscentService.shared
    var body: some View {
        let g = service.ascentGeometry
        let wing = g.floats ? 75 : g.compactActivityWingWidth
        Button {
            service.select(.ascent)
        } label: {
            HStack(spacing: 0) {
                Text(model.roadmap?.weeks[model.index / 7].libraryTopics?.first ?? "Ascent")
                    .frame(width: wing).clipped()
                Color.clear.frame(width: g.floats ? 0 : g.compactActivityCameraGap)
                Group {
                    if let clock = model.plan.clock {
                        AscentTime(clock: clock)
                    } else if let day = model.day {
                        Text("\(model.count(day))/4")
                    } else {
                        Text("Open")
                    }
                }.frame(width: wing).clipped()
            }.lineLimit(1).minimumScaleFactor(0.65).font(.system(size: 12, weight: .semibold)).foregroundStyle(
                Color.ice
            )
            .frame(maxWidth: .infinity, maxHeight: .infinity).contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityLabel("Open Ascent lesson")
    }
}

struct AscentChecklist: View {
    @ObservedObject var model: AscentService
    let day: AscentDailySession
    var didToggle: (UUID) -> Void = { _ in }
    var openBrief: ((UUID) -> Void)?
    var body: some View {
        VStack(spacing: 0) {
            ForEach(day.subtasks) { task in
                let done = model.plan.completedTaskIDs.contains(task.id)
                let skip = model.plan.skippedTaskIDs.contains(task.id)
                if task.id != day.subtasks.first?.id { Divider() }
                HStack(spacing: 10) {
                    Button {
                        model.plan.toggle(day, task.id, today: StudyDay.index())
                        model.chosen = nil
                        didToggle(task.id)
                    } label: {
                        Image(systemName: done ? "checkmark.circle.fill" : skip ? "forward.circle" : "circle").font(
                            .system(size: 17)
                        ).foregroundStyle(done ? Color.learned : Color.ice)
                    }.accessibilityLabel((done ? "Undo " : "Complete ") + task.title)
                    Button {
                        if let openBrief { openBrief(task.id) } else { model.openTask(task.id, in: day) }
                    } label: {
                        HStack(spacing: 10) {
                            Text(AscentBrief(day: day, slot: day.subtasks.firstIndex(of: task) ?? 0).title)
                                .strikethrough(done).multilineTextAlignment(.leading).fixedSize(
                                    horizontal: false, vertical: true
                                )
                                .frame(maxWidth: .infinity, alignment: .leading).contentShape(Rectangle())
                            Text("\(task.estimatedMinutes)m").foregroundStyle(
                                model.current?.id == task.id ? Color.ice : Color.ash)
                            Image(systemName: "chevron.right").font(.caption).foregroundStyle(Color.ash)
                        }.padding(.vertical, 9).contentShape(Rectangle())
                    }.help("Open task brief")
                }.font(.system(size: 13)).contextMenu {
                    Button("Select for focus") { model.chosen = task.id }
                    Button(skip ? "Restore task" : "Skip without credit") {
                        if skip {
                            model.plan.skippedTaskIDs.remove(task.id)
                        } else {
                            model.plan.skippedTaskIDs.insert(task.id)
                        }
                    }.disabled(done)
                    Button("Postpone until tomorrow") { model.plan.postponed[task.id] = max(0, StudyDay.index() + 1) }
                        .disabled(done)
                    if model.plan.postponed[task.id] != nil {
                        Button("Remove postponement") { model.plan.postponed[task.id] = nil }
                    }
                }
            }
        }.buttonStyle(.plain).padding(.horizontal, 12).ascentGlass()
    }
}
struct AscentLinks: View {
    @ObservedObject var model: AscentService
    let rows: [AscentMaterial]
    var body: some View {
        ForEach(rows) { item in
            if let url = URL(string: item.url), url.scheme == "https" {
                HStack {
                    Button {
                        if !model.plan.bookmarks.insert(item.url).inserted { model.plan.bookmarks.remove(item.url) }
                    } label: {
                        Image(systemName: model.plan.bookmarks.contains(item.url) ? "bookmark.fill" : "bookmark")
                            .padding(7).background(.cyan.opacity(0.12), in: RoundedRectangle(cornerRadius: 8))
                    }.accessibilityLabel("Bookmark " + item.title)
                    Link(destination: url) {
                        HStack {
                            VStack(alignment: .leading) {
                                Text(item.title).font(.system(size: 12, weight: .medium)).multilineTextAlignment(
                                    .leading)
                                Text(url.host() ?? item.url).font(.caption).foregroundStyle(Color.ash)
                                if ["leetcode.com", "linuxjourney.com", "genai.owasp.org"].contains(url.host() ?? "") {
                                    Text("Automated check blocked (403)").font(.caption2)
                                }
                            }
                            Spacer()
                            Text(item.kind).font(.caption2).padding(4).background(.white.opacity(0.08), in: Capsule())
                            Image(systemName: "arrow.up.right")
                        }
                    }
                }.buttonStyle(.plain).padding(8).ascentGlass()
            }
        }
    }
}
struct AscentReviews: View {
    @ObservedObject var model: AscentService
    var body: some View {
        let ids = model.plan.due(StudyDay.index())
        Text("Review intervals · 1 / 3 / 7 / 14 / 30 days").foregroundStyle(Color.ash)
        if ids.isEmpty { Text(model.plan.paused ? "Roadmap paused" : "No reviews due today") }
        ForEach(ids, id: \.self) { id in
            if let d = model.roadmap?.days.first(where: { $0.id == id }) {
                Text(d.title).bold()
                Text(d.assessment ?? "")
                AscentRatings(model: model, id: id)
            }
        }
    }
}
struct AscentRatings: View {
    @ObservedObject var model: AscentService
    let id: UUID
    var body: some View {
        HStack {
            ForEach(AscentConfidence.allCases, id: \.self) { level in
                Button(level.rawValue.capitalized) { model.plan.rate(id, level, today: StudyDay.index()) }
                    .tint(model.plan.ratings[id] == level ? Color.ice : Color.gray)
            }
        }.buttonStyle(.bordered).controlSize(.small)
    }
}
struct AscentDashboardView: View {
    @ObservedObject var service: NotchService
    @ObservedObject private var m = AscentService.shared
    @Environment(\.notchSettingsPreview) private var preview
    @Environment(\.accessibilityReduceMotion) private var reduce
    @State private var celebration: UUID?
    @State private var lastToggle: UUID?
    @State private var middle: CGFloat = 245
    private func dashboard(_ target: String, _ tab: String = "Overview") {
        service.perform {
            AscentWindow.shared.show(section: target, tab: tab)
        }
    }
    var body: some View {
        VStack(spacing: 9) {
            HStack(spacing: 3) {
                ForEach(["Today", "Materials", "Focus", "Revision"], id: \.self) { name in
                    Button {
                        m.page = name
                    } label: {
                        Text(name).padding(.vertical, 6).frame(maxWidth: .infinity).background(
                            m.page == name ? Color.ice : .clear, in: Capsule()
                        ).foregroundStyle(m.page == name ? Color.black : .white)
                    }
                }
                Button("Dashboard ↗") { dashboard("Overview") }.padding(.horizontal, 5)
            }.buttonStyle(.plain).font(.system(size: 12, weight: .medium)).lineLimit(1).minimumScaleFactor(0.7).padding(
                4
            ).ascentGlass()
            if let error = m.error {
                Text(error).font(.caption)
                Button("Retry") { m.retry() }
            }
            if let day = m.day {
                ScrollView {
                    VStack(alignment: .leading, spacing: 10) { content(day) }.frame(
                        maxWidth: .infinity, alignment: .leading
                    )
                    .onGeometryChange(for: CGFloat.self) {
                        $0.size.height
                    } action: {
                        middle = ceil($0)
                    }
                }.scrollBounceBehavior(.basedOnSize).id(m.page)
                footer(day).frame(height: 34)
            } else if m.error == nil {
                Text("Ascent is unavailable").foregroundStyle(.secondary)
            }
        }.frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .notchBand(
                leading: { Label("Ascent", systemImage: "mountain.2.fill").foregroundStyle(Color.ice) },
                trailing: { if let day = m.day { Text("\(m.count(day))/4 today") } }
            )
            .onChange(of: middle, initial: true) { _, value in if !preview { service.measureAscent(value + 95) } }
            .onChange(of: m.day.map(m.count)) { old, new in if old == 3 && new == 4 { celebration = m.day?.id } }
            .animation(reduce ? nil : .spring(duration: 0.35), value: celebration)
            .task { m.syncWithPreferences() }
    }
    @ViewBuilder func content(_ day: AscentDailySession) -> some View {
        switch m.page {
        case "Materials":
            Text("Day \(m.index+1) · " + day.title).font(.headline)
            AscentLinks(model: m, rows: m.roadmap?.materials(m.index) ?? [])
        case "Focus": focus
        case "Revision": AscentReviews(model: m)
        default:
            if celebration == day.id && m.count(day) == 4 {
                Label("Well done, Nikhil", systemImage: "checkmark.circle.fill").font(.title2).foregroundStyle(
                    Color.learned)
                Text(day.title)
                if m.index < 223 { Text("Next: " + (m.roadmap?.days[m.index + 1].title ?? "")) }
                if let lastToggle {
                    Button("Undo completion") {
                        celebration = nil
                        m.plan.toggle(day, lastToggle, today: StudyDay.index())
                    }
                } else {
                    Button("Show checklist") { celebration = nil }
                }
            } else {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        let topic = m.roadmap?.weeks[m.index / 7].libraryTopics?.first ?? ""
                        Text(topic.uppercased() + String(format: " · WEEK %02d", m.index / 7 + 1)).font(
                            .system(size: 10, weight: .semibold)
                        ).tracking(1).foregroundStyle(Color.ice)
                        Text(day.title).font(.system(size: 20, weight: .semibold)).fixedSize(
                            horizontal: false, vertical: true)
                        let left = day.subtasks.filter { !m.plan.completedTaskIDs.contains($0.id) }.reduce(0) {
                            $0 + $1.estimatedMinutes
                        }
                        Text(String(format: "Day %02d / 224 · %d min remaining", m.index + 1, left)).foregroundStyle(
                            Color.ash)
                    }
                    Spacer()
                    ZStack {
                        ForEach(0..<4, id: \.self) { i in
                            Circle().trim(from: 0.01, to: 0.24).stroke(
                                i < m.count(day) ? Color.ice : .white.opacity(0.16), lineWidth: 4
                            ).rotationEffect(.degrees(Double(i * 90 - 90)))
                        }
                        Text("\(m.count(day))/4").bold()
                    }.frame(width: 54, height: 54).padding(3)
                }
                AscentChecklist(
                    model: m, day: day, didToggle: { lastToggle = $0 },
                    openBrief: { id in
                        service.perform { AscentWindow.shared.showTask(id, in: day) }
                    })
            }
        }
    }
    @ViewBuilder var focus: some View {
        let active = m.plan.clock
        let title = active?.session.taskID.flatMap { id in
            m.roadmap?.days.flatMap(\.subtasks).first(where: { $0.id == id })?.title
        }
        Text(active?.rest == true ? "Break" : title ?? m.current?.title ?? "Select a task in Today")
        Group {
            if let active {
                AscentTime(clock: active, large: true)
            } else {
                Text(String(format: "%02d:00", m.plan.focus)).monospacedDigit()
            }
        }.font(.system(size: 65, weight: .medium)).frame(maxWidth: .infinity)
        if active == nil {
            HStack {
                ForEach([15, 25, 45, 50, 60, 90], id: \.self) { n in Button("\(n)") { m.plan.focus = n } }
                Stepper("\(m.plan.focus)m", value: $m.plan.focus, in: 1...240)
            }.controlSize(.small)
            HStack {
                Text("Break")
                ForEach([5, 10, 15], id: \.self) { n in Button("\(n)") { m.plan.rest = n } }
                Stepper("\(m.plan.rest)m", value: $m.plan.rest, in: 1...240)
                Button("Start break") { m.start(rest: true) }
            }.controlSize(.small)
        }
    }
    @ViewBuilder func footer(_ day: AscentDailySession) -> some View {
        HStack {
            if m.page == "Focus" {
                if let clock = m.plan.clock {
                    Button(clock.rest ? "Skip break" : "End") { m.finish() }
                    Button("Restart") { m.restart() }
                    Button(clock.deadline == nil ? "Resume" : "Pause") {
                        clock.deadline == nil ? m.resume() : m.pause()
                    }.buttonStyle(.borderedProminent).tint(.ice)
                } else {
                    Button("Start focus") { m.start() }.disabled(m.current == nil)
                }
                Spacer()
                Button("Collapse") { service.collapse() }
            } else if m.page == "Revision" {
                Button("Review history") { dashboard("Revision") }
            } else if m.page == "Today" && celebration == day.id && m.count(day) == 4 {
                Button("Roadmap") { dashboard("Roadmap") }
                Button("Done") {
                    celebration = nil
                    service.collapse()
                }
            } else {
                if m.page == "Today" {
                    Button("Materials") { m.page = "Materials" }
                } else {
                    Button("Full assignment") { dashboard("My lesson", "Assignment") }
                }
                Button {
                    if m.plan.clock == nil { m.start() }
                    m.page = "Focus"
                } label: {
                    Text(
                        m.plan.clock != nil
                            ? "Show timer" : m.page == "Today" ? "Start focus · \(m.plan.focus)m" : "Start studying"
                    ).foregroundStyle(.black).frame(maxWidth: .infinity).padding(.vertical, 7).background(
                        Color.ice, in: Capsule())
                }.buttonStyle(.plain).disabled(m.current == nil && m.plan.clock == nil)
                Button {
                    dashboard("My lesson")
                } label: {
                    Image(systemName: "arrow.up.right")
                }.accessibilityLabel("Open lesson")
            }
        }
    }
}
