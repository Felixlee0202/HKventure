import Foundation
import SwiftData

@Model
final class PlannerItem {
    @Attribute(.unique) var id: UUID
    // Make this optional to support free-form planner items without a linked attraction
    var attractionID: UUID?
    var title: String
    var day: Date
    var startTime: Date
    var endTime: Date
    var location: String?

    init(
        attractionID: UUID? = nil,
        title: String,
        day: Date,
        startTime: Date,
        endTime: Date,
        location: String? = nil
    ) {
        self.id = UUID()
        self.attractionID = attractionID
        self.title = title
        self.day = day
        self.startTime = startTime
        self.endTime = endTime
        self.location = location
    }
}
