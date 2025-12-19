//
//  AppState.swift
//  HKventure
//

import Foundation
import Combine

// If you already have this, ensure it conforms to ObservableObject
final class AppState: ObservableObject {
    // Example properties; keep your existing ones
    @Published var selectedTab: Int = 0
    @Published var language: Language = .en
}
