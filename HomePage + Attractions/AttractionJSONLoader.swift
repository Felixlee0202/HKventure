import Foundation

// Single, canonical JSON loader for Attraction.
// Ensure there is no other AttractionJSONLoader in the project/targets.

enum AttractionJSONLoader {

    // JSON DTOs that mirror file structure
    struct LocalizedDTO: Codable {
        var en: String?
        var zh: String?
        var es: String?
        var fr: String?
        var de: String?
    }

    struct AttractionDTO: Codable {
        var id: String?            // optional; used for stable IDs if provided
        var name: LocalizedDTO
        var summary: LocalizedDTO
        var category: String
        var district: String
        var transport: String
        var latitude: Double
        var longitude: Double
        var photos: [String]?
        var rating: Double?
    }

    // Load a single file; returns [] on missing/decoding error.
    static func loadFromBundle(fileName: String = "AttractionList") -> [Attraction] {
        guard let url = Bundle.main.url(forResource: fileName, withExtension: "json") else {
            print("⚠️ JSON not found in bundle: \(fileName).json")
            return []
        }
        do {
            let data = try Data(contentsOf: url)
            print("📦 \(fileName).json bytes: \(data.count)")
            let decoder = JSONDecoder()
            let dtos = try decoder.decode([AttractionDTO].self, from: data)
            let models = dtos.compactMap { makeModel(from: $0) }
            let skipped = dtos.count - models.count
            print("✅ Loaded \(models.count)/\(dtos.count) attractions from \(fileName).json (skipped \(skipped))")
            return models
        } catch {
            print("❌ Decode failed for \(fileName).json:", error.localizedDescription)
            return []
        }
    }

    // Load primary and optional secondary file; concatenate results.
    static func loadCombinedFromBundle(primary: String, secondary: String? = nil) -> [Attraction] {
        var all: [Attraction] = []
        let first = loadFromBundle(fileName: primary)
        all.append(contentsOf: first)
        if let s = secondary {
            let more = loadFromBundle(fileName: s)
            all.append(contentsOf: more)
        }
        // Deduplicate by id if any overlaps across files
        var seen = Set<UUID>()
        let unique = all.filter { seen.insert($0.id).inserted }
        if all.count != unique.count {
            print("ℹ️ De-duplicated \(all.count - unique.count) duplicate attractions by id")
        }
        print("📊 Total attractions combined: \(unique.count)")
        return unique
    }

    // Map DTO to SwiftData model safely
    private static func makeModel(from dto: AttractionDTO) -> Attraction? {
        // Normalize or fallback category
        let cat = Category.fromJSON(dto.category)

        // Build LocalizedString with safe defaults (nil -> "")
        let name = LocalizedString(
            en: dto.name.en ?? "",
            zh: dto.name.zh ?? "",
            es: dto.name.es ?? "",
            fr: dto.name.fr ?? "",
            de: dto.name.de ?? ""
        )
        let summary = LocalizedString(
            en: dto.summary.en ?? "",
            zh: dto.summary.zh ?? "",
            es: dto.summary.es ?? "",
            fr: dto.summary.fr ?? "",
            de: dto.summary.de ?? ""
        )

        // Validate or default photos and rating
        var photos = (dto.photos ?? []).map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
        photos.removeAll(where: { $0.isEmpty })
        let rating = dto.rating ?? 0

        // Stabilize UUIDs if JSON provides one
        let uuid: UUID = {
            if let s = dto.id, let u = UUID(uuidString: s) { return u }
            return UUID()
        }()

        // Trim district/transport for cleanliness
        let district = dto.district.trimmingCharacters(in: .whitespacesAndNewlines)
        let transport = dto.transport.trimmingCharacters(in: .whitespacesAndNewlines)

        return Attraction(
            id: uuid,
            name: name,
            summary: summary,
            category: cat,
            district: district,
            transport: transport,
            latitude: dto.latitude,
            longitude: dto.longitude,
            photos: photos,
            rating: rating
        )
    }
}
