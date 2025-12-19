//
//  Comment.swift
//  HKventure
//
//  Created by Lee Long Kwan on 18/11/2025.
//


import Foundation
import SwiftData

@Model
final class Comment {
    @Attribute(.unique) var id: UUID
    var attractionID: UUID
    var author: String
    var text: String
    var createdAt: Date
    var rating: Int?

    init(
        id: UUID = UUID(),
        attractionID: UUID,
        author: String,
        text: String,
        createdAt: Date = Date(),
        rating: Int? = nil
    ) {
        self.id = id
        self.attractionID = attractionID
        self.author = author
        self.text = text
        self.createdAt = createdAt
        self.rating = rating
    }
}