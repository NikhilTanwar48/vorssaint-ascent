// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AscentLibraryTopic: Codable, Equatable, Sendable {
    let topic: String
    let links: [Resource]
    struct Resource: Codable, Equatable, Sendable {
        let title, url: String
    }
}

extension AscentRoadmap {
    var days: [AscentDailySession] { weeks.flatMap(\.sessions) }
    func materials(_ index: Int) -> [AscentMaterial] {
        let week = weeks[index / 7]
        var rows = week.sessions[index % 7].materials
        for topic in (week.libraryTopics ?? []) + ["DSA"] {
            for link in library?.first(where: { $0.topic == topic })?.links ?? [] {
                rows.append(AscentMaterial(kind: topic, title: link.title, url: link.url))
            }
        }
        var seen = Set<String>()
        return rows.filter { seen.insert($0.url).inserted }
    }
}
