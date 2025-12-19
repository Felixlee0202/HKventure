//
//  Trip.swift
//  HKventure
//

import Foundation
import SwiftData

@Model
final class Trip {
    @Attribute(.unique) var id: UUID
    var title: String
    var startDate: Date
    var endDate: Date
    var companions: [String]
    var createdAt: Date
    var items: [TripItem] = []
    var hotel: Hotel?

    init(title: String, startDate: Date, endDate: Date, companions: [String] = []) {
        self.id = UUID()
        self.title = title
        self.startDate = startDate
        self.endDate = endDate
        self.companions = companions
        self.createdAt = Date()
    }
}

@Model
final class TripItem {
    @Attribute(.unique) var id: UUID
    var tripID: UUID
    var attractionID: UUID
    var day: Date
    var time: Date
    var memo: String?

    init(tripID: UUID, attractionID: UUID, day: Date, time: Date, memo: String? = nil) {
        self.id = UUID()
        self.tripID = tripID
        self.attractionID = attractionID
        self.day = day
        self.time = time
        self.memo = memo
    }
}
