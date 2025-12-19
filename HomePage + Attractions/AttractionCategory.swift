//
//  AttractionCategory.swift
//  HKventure
//

import Foundation

enum AttractionCategory: String, CaseIterable, Codable, Identifiable {
    case landmark = "Landmark"
    case food = "Food"
    case culture = "Culture"
    case shopping = "Shopping"

    var id: String { rawValue }

    var modelCategory: Category {
        switch self {
        case .landmark: return .landmark
        case .food:     return .food
        case .culture:  return .culture
        case .shopping: return .shopping
        }
    }
}
