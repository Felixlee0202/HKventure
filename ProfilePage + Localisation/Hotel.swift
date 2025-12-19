//
//  Hotel.swift
//  HKventure
//
//  Created by Lee Long Kwan on 18/11/2025.
//


import Foundation
import SwiftData

@Model
final class Hotel {
    @Attribute(.unique) var id: UUID
    var name: String
    var address: String
    var latitude: Double
    var longitude: Double
    var notes: String?

    init(
        id: UUID = UUID(),
        name: String,
        address: String,
        latitude: Double,
        longitude: Double,
        notes: String? = nil
    ) {
        self.id = id
        self.name = name
        self.address = address
        self.latitude = latitude
        self.longitude = longitude
        self.notes = notes
    }
}