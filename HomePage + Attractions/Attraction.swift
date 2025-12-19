import Foundation
import SwiftData
import CoreLocation

@Model
final class Attraction {
    @Attribute(.unique) var id: UUID
    var name: LocalizedString
    var summary: LocalizedString
    var category: Category
    var district: String
    var transport: String
    var latitude: Double
    var longitude: Double
    var photos: [String]
    var rating: Double
    
    init(
        id: UUID = UUID(),
        name: LocalizedString,
        summary: LocalizedString,
        category: Category,
        district: String,
        transport: String,
        latitude: Double,
        longitude: Double,
        photos: [String],
        rating: Double
    ) {
        self.id = id
        self.name = name
        self.summary = summary
        self.category = category
        self.district = district
        self.transport = transport
        self.latitude = latitude
        self.longitude = longitude
        self.photos = photos
        self.rating = rating
    }
    
    var coordinate: CLLocationCoordinate2D {
        CLLocationCoordinate2D(latitude: latitude, longitude: longitude)
    }
    
    // Convenience: first non-empty photo filename
    //var primaryPhotoFilename: String? {
    // photos.first(where: { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty })
}

enum Category: String, Codable, CaseIterable, Identifiable {
    case landmark = "Landmark"
    case food = "Food"
    case culture = "Culture"
    case shopping = "Shopping"
    var id: String { rawValue }
}

// JSON category normalization
extension Category {
    static func fromJSON(_ raw: String) -> Category {
        // try exact
        if let exact = Category(rawValue: raw) { return exact }
        let v = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        switch v {
        case "landmark", "sightseeing", "nature", "park", "transport", "beach",
             "hike", "trail", "neighborhood", "outdoors", "viewpoint",
             "mountain", "peak", "harbour", "harbor", "island":
            return .landmark
        case "food", "dining", "restaurant", "eat", "cafe", "coffee", "bar",
             "dessert", "street food", "bakery", "tea", "seafood":
            return .food
        case "culture", "museum", "heritage", "temple", "history", "art",
             "gallery", "exhibition", "performing arts", "festival":
            return .culture
        case "shopping", "market", "mall", "bazaar", "outlet", "souvenir",
             "antique":
            return .shopping
        default:
            // Fallback so we don’t drop items
            return .landmark
        }
    }
}

// Seed/migrate from JSON loader
extension Attraction {
    static var demos: [Attraction] { [] }

    @MainActor
    static func seedIfNeeded(context: ModelContext) {
        if let count = try? context.fetchCount(FetchDescriptor<Attraction>()), count > 0 {
            print("ℹ️ Seed skipped: store already has \(count) attractions")
            return
        }
        let loaded = AttractionJSONLoader.loadCombinedFromBundle(primary: "AttractionList", secondary: "AttractionList_2")
        guard !loaded.isEmpty else {
            print("❌ Seed skipped: no attractions loaded from JSON")
            return
        }
        for a in loaded { context.insert(a) }
        do {
            try context.save()
            print("✅ Seeded \(loaded.count) attractions")
        } catch {
            print("❌ Save after seed failed:", error.localizedDescription)
        }
    }

    @MainActor
    static func migrateCategoriesIfNeeded(context: ModelContext) {
        let fd = FetchDescriptor<Attraction>()
        guard let items = try? context.fetch(fd), !items.isEmpty else { return }
        var changed = false
        for a in items {
            let normalized = Category.fromJSON(a.category.rawValue)
            if normalized != a.category {
                a.category = normalized
                changed = true
            }
        }
        if changed {
            do { try context.save(); print("✅ Category migration saved") } catch {
                print("❌ Category migration save failed:", error.localizedDescription)
            }
        }
    }
}
