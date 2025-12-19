//
//  Conversation.swift
//  HKventure
//

import Foundation
import SwiftData

// Namespace the chat models to avoid any symbol clashes.
enum ChatModels {
    @Model
    final class Conversation {
        @Attribute(.unique) var id: UUID
        var title: String
        @Attribute(.unique) var participantsKey: String
        var participantNames: [String]
        @Relationship(deleteRule: .cascade) var messages: [Message]
        var createdAt: Date
        var updatedAt: Date

        init(title: String, participantsKey: String, participantNames: [String]) {
            self.id = UUID()
            self.title = title
            self.participantsKey = participantsKey
            self.participantNames = participantNames
            self.messages = []
            self.createdAt = Date()
            self.updatedAt = Date()
        }
    }

    @Model
    final class Message {
        @Attribute(.unique) var id: UUID
        var sender: String
        var text: String
        var timestamp: Date

        init(sender: String, text: String, timestamp: Date = Date()) {
            self.id = UUID()
            self.sender = sender
            self.text = text
            self.timestamp = timestamp
        }
    }
}

extension ChatModels.Conversation: Identifiable {}
