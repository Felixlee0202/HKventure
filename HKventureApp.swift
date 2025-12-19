//
//  HKventureApp.swift
//  HKventure
//

import SwiftUI
import SwiftData

@main
struct HKventureApp: App {
    // SwiftData container (your schema preserved)
    let container: ModelContainer = {
        let schema = Schema([
            Trip.self,
            TripItem.self,
            Attraction.self,
            CommunityPost.self,
            PlannerItem.self,
            ChatModels.Conversation.self, // updated
            ChatModels.Message.self       // updated
        ])
        let config = ModelConfiguration("HKventure")
        return try! ModelContainer(for: schema, configurations: [config])
    }()

    // App-wide state
    @StateObject private var appState = AppState()
    @StateObject private var authVM = AuthViewModel()

    var body: some Scene {
        WindowGroup {
            RootGateView()
                .modelContainer(container)
                .environmentObject(appState)
                .environmentObject(authVM)
                .preferredColorScheme(.light)
                .task { @MainActor in
                    let ctx = container.mainContext
                    Attraction.migrateCategoriesIfNeeded(context: ctx)
                    Attraction.seedIfNeeded(context: ctx)
                    let count = (try? ctx.fetchCount(FetchDescriptor<Attraction>())) ?? -1
                    print("🧭 DEBUG after seed: Attraction count =", count)
                }
        }
    }
}
