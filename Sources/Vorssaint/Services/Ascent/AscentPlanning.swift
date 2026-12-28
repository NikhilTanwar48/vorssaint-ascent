// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Vorssaint

import Foundation

struct AscentProject: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    var name: String
    var description: String
    var technologies: [String]
    var roadmapWeeks: [Int]
    var repositoryURL: URL?
    var startDate: Date?
    var targetDate: Date?
    var completion: Double
    var notes: String
}

struct AscentResource: Codable, Equatable, Identifiable, Sendable {
    let id: UUID
    let title: String
    let provider: String
    let url: URL
    let weeks: [Int]
}

enum AscentPlanning {
    static let projects = [
        "Personal Finance Analytics", "Formula 1 Data Engineering Platform",
        "Automotive Predictive Maintenance", "Multilingual Complaint Classifier",
        "Intelligent Job Description Analyzer", "University Knowledge Assistant",
        "AutoMind — Automotive Intelligence Platform"
    ].map {
        AscentProject(id: UUID(), name: $0, description: "Personal AI Engineering portfolio project.",
                      technologies: [], roadmapWeeks: [], repositoryURL: nil, startDate: nil,
                      targetDate: nil, completion: 0, notes: "")
    }

    static let resources = [
        AscentResource(id: UUID(), title: "CS50P", provider: "Harvard", url: URL(string: "https://cs50.harvard.edu/python/")!, weeks: [1]),
        AscentResource(id: UUID(), title: "Python Documentation", provider: "Python", url: URL(string: "https://docs.python.org/3/")!, weeks: [1, 2, 3]),
        AscentResource(id: UUID(), title: "Kaggle Learn", provider: "Kaggle", url: URL(string: "https://www.kaggle.com/learn")!, weeks: [4, 11]),
        AscentResource(id: UUID(), title: "FastAPI Documentation", provider: "FastAPI", url: URL(string: "https://fastapi.tiangolo.com/")!, weeks: [7]),
        AscentResource(id: UUID(), title: "PyTorch Tutorials", provider: "PyTorch", url: URL(string: "https://pytorch.org/tutorials/")!, weeks: [16]),
        AscentResource(id: UUID(), title: "Hugging Face Learn", provider: "Hugging Face", url: URL(string: "https://huggingface.co/learn")!, weeks: [17, 18]),
        AscentResource(id: UUID(), title: "Docker Documentation", provider: "Docker", url: URL(string: "https://docs.docker.com/")!, weeks: [29]),
        AscentResource(id: UUID(), title: "Full Stack Deep Learning", provider: "FSDL", url: URL(string: "https://fullstackdeeplearning.com/")!, weeks: [31, 32])
    ]
}
