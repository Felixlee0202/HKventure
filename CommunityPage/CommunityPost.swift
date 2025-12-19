//
//  CommunityPost.swift
//  HKventure
//

import Foundation
import SwiftData

@Model
final class CommunityPost {
    @Attribute(.unique) var id: UUID
    var author: String
    var likeCount: Int
    var comments: [String]
    var trip: Trip
    var createdAt: Date

    init(author: String, likeCount: Int = 0, comments: [String] = [], trip: Trip) {
        self.id = UUID()
        self.author = author
        self.likeCount = likeCount
        self.comments = comments
        self.trip = trip
        self.createdAt = Date()
    }
}
