//
//  RootTabView.swift
//  HKventure
//
//  Created by Lee Long Kwan on 16/11/2025.
//

import SwiftUI
import SwiftData

enum Tab: Int, Hashable, CaseIterable {
    case home = 0
    case chat = 1
    case planner = 2
    case community = 3
    case profile = 4
}

struct RootTabView: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var auth: AuthViewModel
    @Environment(\.modelContext) private var context

    var body: some View {
        TabView(selection: Binding(
            get: { Tab(rawValue: app.selectedTab) ?? .home },
            set: { app.selectedTab = $0.rawValue }
        )) {

            // Home
            NavigationStack {
                HomePage()
                    .navigationTitle(LocalizationService.t("home.title", app.language))
            }
            .tabItem {
                Label(LocalizationService.t("home.title", app.language), systemImage: "house.fill")
            }
            .tag(Tab.home)

            // Chat
            NavigationStack {
                ChatPage()
                    .navigationTitle(LocalizationService.t("chat.title", app.language))
            }
            .tabItem {
                Label(LocalizationService.t("chat.title", app.language), systemImage: "bubble.left.and.bubble.right.fill")
            }
            .tag(Tab.chat)

            // Planner
            NavigationStack {
                PlannerPage()
                    .navigationTitle(LocalizationService.t("planner.title", app.language))
            }
            .tabItem {
                Label(LocalizationService.t("planner.title", app.language), systemImage: "calendar")
            }
            .tag(Tab.planner)

            // Community
            NavigationStack {
                CommunityPage()
                    .navigationTitle(LocalizationService.t("community.title", app.language))
            }
            .tabItem {
                Label(LocalizationService.t("community.title", app.language), systemImage: "person.3.fill")
            }
            .tag(Tab.community)

            // Profile
            NavigationStack {
                ProfilePage()
                    .navigationTitle(LocalizationService.t("profile.title", app.language))
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button(role: .destructive) {
                                auth.logout()
                            } label: {
                                Image(systemName: "rectangle.portrait.and.arrow.right")
                            }
                            .accessibilityLabel("Log out")
                        }
                    }
            }
            .tabItem {
                Label(LocalizationService.t("profile.title", app.language), systemImage: "person.circle.fill")
            }
            .tag(Tab.profile)
        }
        .tint(DS.accent)
        .background(DS.bg)
        .preferredColorScheme(.light) // keep if you want consistent light mode
    }
}
