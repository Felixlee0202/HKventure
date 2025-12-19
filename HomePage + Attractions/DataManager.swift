//
//  DataManager.swift
//  HKventure
//
//  Handles data persistence using JSON files (User + Favorites).
//  SwiftData remains source of truth for Trip/TripItem/etc.
//

import Foundation

final class DataManager {
    static let shared = DataManager()
    
    private let fileManager = FileManager.default
    private let documentsDirectory: URL
    private let userFileName = "user.json"
    private let favoritesFileName = "favorites.json"
    // Note: Removed tripsFileName and trip methods to avoid Codable requirement.

    private init() {
        documentsDirectory = fileManager.urls(for: .documentDirectory, in: .userDomainMask)[0]
        print("📁 Data directory: \(documentsDirectory.path)")
    }
    
    // MARK: - Generic helpers
    
    private func saveCodable<T: Codable>(_ data: T, to fileName: String) {
        let fileURL = documentsDirectory.appendingPathComponent(fileName)
        do {
            let encoder = JSONEncoder()
            encoder.dateEncodingStrategy = .iso8601
            encoder.outputFormatting = .prettyPrinted
            let jsonData = try encoder.encode(data)
            try jsonData.write(to: fileURL)
            print("✅ Saved \(fileName)")
        } catch {
            print("❌ Error saving \(fileName): \(error.localizedDescription)")
        }
    }
    
    private func loadCodable<T: Codable>(_ type: T.Type, from fileName: String) -> T? {
        let fileURL = documentsDirectory.appendingPathComponent(fileName)
        guard fileManager.fileExists(atPath: fileURL.path) else {
            print("⚠️ File \(fileName) does not exist")
            return nil
        }
        do {
            let jsonData = try Data(contentsOf: fileURL)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601
            let data = try decoder.decode(type, from: jsonData)
            print("✅ Loaded \(fileName)")
            return data
        } catch {
            print("❌ Error loading \(fileName): \(error.localizedDescription)")
            return nil
        }
    }
    
    private func deleteFile(_ fileName: String) {
        let fileURL = documentsDirectory.appendingPathComponent(fileName)
        do {
            try fileManager.removeItem(at: fileURL)
            print("✅ Deleted \(fileName)")
        } catch {
            print("❌ Error deleting \(fileName): \(error.localizedDescription)")
        }
    }
    
    // MARK: - User Methods (Codable)
    
    func saveUser(_ user: User) {
        saveCodable(user, to: userFileName)
    }
    
    func loadUser() -> User? {
        loadCodable(User.self, from: userFileName)
    }
    
    func deleteUser() {
        deleteFile(userFileName)
    }
    
    // MARK: - Favorites Methods (Codable)
    
    func saveFavorites(_ favorites: [String]) {
        saveCodable(favorites, to: favoritesFileName)
    }
    
    func loadFavorites() -> [String]? {
        loadCodable([String].self, from: favoritesFileName)
    }
    
    func deleteFavorites() {
        deleteFile(favoritesFileName)
    }
    
    // MARK: - Clear All Data (JSON-based only)
    
    func clearAllData() {
        deleteUser()
        deleteFavorites()
        print("🧹 All JSON data cleared")
    }
    
    // MARK: - Export (JSON-based only)
    // Note: Export here includes only JSON-managed pieces (user, favorites).
    
    func exportAllData() -> URL? {
        let exportURL = documentsDirectory.appendingPathComponent("hkventure_backup.json")
        let payload = ExportPayload(
            user: loadUser(),
            favorites: loadFavorites() ?? [],
            exportDate: ISO8601DateFormatter().string(from: Date())
        )
        do {
            let data = try JSONEncoder().encode(payload)
            try data.write(to: exportURL)
            print("✅ Exported JSON data to \(exportURL.path)")
            return exportURL
        } catch {
            print("❌ Error exporting JSON data: \(error.localizedDescription)")
            return nil
        }
    }
}

private struct ExportPayload: Codable {
    let user: User?
    let favorites: [String]
    let exportDate: String
}
