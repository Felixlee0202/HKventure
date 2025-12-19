//
//  HomePage.swift
//  HKventure
//
//  Created by Lee Long Kwan on 16/11/2025.
//

import SwiftUI
import SwiftData

struct HomePage: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context
    @Environment(\.horizontalSizeClass) private var hSizeClass

    // Persist seeding flag across launches so we don’t reseed repeatedly
    @AppStorage("didSeedAttractions") private var didSeedPersist = false

    // UI state
    @State private var query: String = ""
    @State private var selectedCategory: AttractionCategory? = nil
    @State private var sortByRating: Bool = true
    @State private var didSeed = false
    @State private var seedError: String?
    @State private var isRefreshing = false

    // Reactive fetch using @Query; default sort by rating desc
    // Use stable sort by name as a tie-breaker to avoid reordering flicker
    @Query(sort: [
        SortDescriptor(\Attraction.rating, order: .reverse),
        SortDescriptor(\Attraction.district, order: .forward)
    ])
    private var fetchedAttractions: [Attraction]

    // Apply in-memory filters
    private var filteredAttractions: [Attraction] {
        var items = fetchedAttractions

        // Category filter (compare to Attraction.Category directly)
        if let cat = selectedCategory {
            items = items.filter { $0.category == cat.modelCategory }
        }

        // Text search across localized name and summary
        let q = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        if !q.isEmpty {
            items = items.filter {
                let name = $0.name.text(for: app.language).lowercased()
                let summary = $0.summary.text(for: app.language).lowercased()
                return name.contains(q) || summary.contains(q)
            }
        }

        // Sort
        if sortByRating {
            items.sort {
                if $0.rating == $1.rating {
                    return $0.name.text(for: app.language)
                        .localizedCaseInsensitiveCompare($1.name.text(for: app.language)) == .orderedAscending
                }
                return $0.rating > $1.rating
            }
        } else {
            items.sort {
                $0.name.text(for: app.language)
                    .localizedCaseInsensitiveCompare($1.name.text(for: app.language)) == .orderedAscending
            }
        }

        return items
    }

    // Helper: localized category titles
    private func localizedTitle(for cat: AttractionCategory) -> String {
        switch cat {
        case .landmark: return LocalizationService.t("Landmark", app.language)
        case .food:     return LocalizationService.t("Food", app.language)
        case .culture:  return LocalizationService.t("Culture", app.language)
        case .shopping: return LocalizationService.t("Shopping", app.language)
        }
    }

    // Helper: current sort label
    private var sortLabel: String {
        sortByRating
        ? LocalizationService.t("Rating", app.language)
        : LocalizationService.t("Name", app.language)
    }

    var body: some View {
        NavigationStack {
            VStack(spacing: 12) {
                // Search bar (forced white)
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundStyle(.secondary)
                    TextField(
                        LocalizationService.t("Search", app.language),
                        text: $query
                    )
                    .textInputAutocapitalization(.never)
                    .autocorrectionDisabled()

                    if !query.isEmpty {
                        Button {
                            query = ""
                        } label: {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundStyle(.secondary)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(LocalizationService.t("Clear search", app.language))
                    }
                }
                .padding(.horizontal, 12)
                .padding(.vertical, 10)
                .background(Color.white)
                .clipShape(RoundedRectangle(cornerRadius: DS.corner))
                .overlay(
                    RoundedRectangle(cornerRadius: DS.corner)
                        .stroke(Color.gray.opacity(0.15), lineWidth: 1)
                )

                // Category control: segmented on compact, chips on regular
                if hSizeClass == .compact {
                    HStack(spacing: 8) {
                        Menu {
                            Button {
                                selectedCategory = nil
                            } label: {
                                Label(LocalizationService.t("All", app.language), systemImage: "line.3.horizontal.decrease.circle")
                            }
                            Divider()
                            ForEach(AttractionCategory.allCases) { cat in
                                Button {
                                    selectedCategory = cat
                                } label: {
                                    Text(localizedTitle(for: cat))
                                }
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "line.3.horizontal.decrease.circle")
                                Text(selectedCategory == nil
                                     ? LocalizationService.t("All", app.language)
                                     : localizedTitle(for: selectedCategory!))
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(Color.gray.opacity(0.15), lineWidth: 1)
                            )
                        }

                        Spacer(minLength: 8)

                        Menu {
                            Picker(LocalizationService.t("Sort", app.language), selection: $sortByRating) {
                                Text(LocalizationService.t("Rating", app.language)).tag(true)
                                Text(LocalizationService.t("Name", app.language)).tag(false)
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.up.arrow.down")
                                Text(LocalizationService.t("Sort", app.language) + ": " + sortLabel)
                                    .lineLimit(1)
                            }
                            .padding(.horizontal, 12)
                            .padding(.vertical, 8)
                            .background(Color.white)
                            .clipShape(Capsule())
                            .overlay(
                                Capsule().stroke(Color.gray.opacity(0.15), lineWidth: 1)
                            )
                        }
                    }
                } else {
                    // Category filter chips (forced white)
                    ScrollView(.horizontal, showsIndicators: false) {
                        HStack(spacing: 8) {
                            FilterChip(
                                title: LocalizationService.t("All", app.language),
                                isSelected: selectedCategory == nil
                            ) { selectedCategory = nil }

                            ForEach(AttractionCategory.allCases, id: \.id) { cat in
                                FilterChip(
                                    title: localizedTitle(for: cat),
                                    isSelected: selectedCategory == cat
                                ) { selectedCategory = cat }
                            }

                            // Sort toggle as chip
                            FilterChip(
                                title: LocalizationService.t("Sort", app.language) + ": " + sortLabel,
                                isSelected: false
                            ) { sortByRating.toggle() }
                        }
                        .padding(.vertical, 4)
                    }
                }

                // Meta row: count and clear
                HStack {
                    let total = fetchedAttractions.count
                    let count = filteredAttractions.count
                    Text("\(count) " + LocalizationService.t("results", app.language) + " • " + "\(total) " + LocalizationService.t("total", app.language))
                        .font(.footnote)
                        .foregroundStyle(.secondary)

                    if selectedCategory != nil || !query.isEmpty {
                        Button {
                            withAnimation {
                                query = ""
                                selectedCategory = nil
                            }
                        } label: {
                            HStack(spacing: 6) {
                                Image(systemName: "arrow.counterclockwise")
                                Text(LocalizationService.t("Reset filters", app.language))
                            }
                        }
                        .buttonStyle(.borderless)
                        .font(.footnote)
                        .foregroundStyle(DS.accent)
                    }

                    Spacer()
                }

                // Results
                Group {
                    if filteredAttractions.isEmpty {
                        VStack(spacing: 10) {
                            ContentUnavailableView(
                                LocalizationService.t("No attraction found", app.language),
                                systemImage: "binoculars",
                                description: Text(LocalizationService.t("try different search", app.language))
                            )
                            HStack(spacing: 8) {
                                if !query.isEmpty {
                                    Button {
                                        query = ""
                                    } label: {
                                        Label(LocalizationService.t("Clear search", app.language), systemImage: "xmark.circle")
                                    }
                                    .buttonStyle(.bordered)
                                    .tint(DS.accent)
                                }
                                if selectedCategory != nil {
                                    Button {
                                        selectedCategory = nil
                                    } label: {
                                        Label(LocalizationService.t("Clear category", app.language), systemImage: "line.3.horizontal.decrease.circle")
                                    }
                                    .buttonStyle(.bordered)
                                }
                            }
                            .padding(.top, 2)
                            if let seedError {
                                Text(seedError)
                                    .font(.footnote)
                                    .foregroundStyle(.red)
                                    .padding(.top, 4)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else {
                        List {
                            if filteredAttractions.count >= 10 {
                                Section {
                                    ScrollView(.horizontal, showsIndicators: false) {
                                        HStack(spacing: 12) {
                                            ForEach(filteredAttractions.prefix(8), id: \.id) { a in
                                                NavigationLink {
                                                    AttractionDetailPage(attraction: a)
                                                } label: {
                                                    AttractionCard(attraction: a, language: app.language)
                                                        .frame(width: 240)
                                                }
                                                .buttonStyle(.plain)
                                            }
                                        }
                                        .padding(.horizontal, 4)
                                        .padding(.vertical, 8)
                                    }
                                } header: {
                                    Text(LocalizationService.t("Featured", app.language))
                                }
                            }

                            Section {
                                // Show ALL filtered items—no slicing
                                ForEach(filteredAttractions, id: \.id) { a in
                                    NavigationLink {
                                        AttractionDetailPage(attraction: a)
                                    } label: {
                                        AttractionRow(attraction: a, language: app.language)
                                    }
                                }
                            }
                        }
                        .listStyle(.plain)
                        .scrollContentBackground(.hidden)
                        .background(Color.white)
                        .refreshable { await refreshSeed() }
                    }
                }
            }
            .padding()
            .navigationTitle(LocalizationService.t("Home", app.language))
            .background(Color.white.ignoresSafeArea())
        }
        .preferredColorScheme(.light)
        .task {
            if !didSeed {
                await migrateAndSeed()
                didSeed = true
            }
            // Debug: verify counts match UI
            Task { await verifySeed() }
        }
    }

    // MARK: - Data bootstrap

    @MainActor
    private func migrateAndSeed() async {
        Attraction.migrateCategoriesIfNeeded(context: context)
        // Only seed once per install unless user pulls-to-refresh
        if !didSeedPersist {
            Attraction.seedIfNeeded(context: context)
            didSeedPersist = true
        }
        await verifySeed()
    }

    @MainActor
    private func refreshSeed() async {
        isRefreshing = true
        defer { isRefreshing = false }
        do {
            let all = try context.fetch(FetchDescriptor<Attraction>())
            for obj in all { context.delete(obj) }
            try context.save()
            Attraction.migrateCategoriesIfNeeded(context: context)
            Attraction.seedIfNeeded(context: context)
            await verifySeed()
        } catch {
            seedError = "Reseed failed: \(error.localizedDescription)"
            print("Reseed failed:", error)
        }
    }

    @MainActor
    private func verifySeed() async {
        do {
            let count = try context.fetchCount(FetchDescriptor<Attraction>())
            print("VerifySeed: attractions in store =", count, "| fetched =", fetchedAttractions.count, "| filtered =", filteredAttractions.count)
            seedError = count == 0 ? "Seeding did not create data." : nil
        } catch {
            seedError = "Fetch failed: \(error.localizedDescription)"
        }
    }
}

// MARK: - Subviews

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.subheadline)
                .fontWeight(isSelected ? .semibold : .regular)
                .padding(.horizontal, 12)
                .padding(.vertical, 8)
                .background(Color.white)
                .foregroundStyle(isSelected ? DS.accent : .primary)
                .clipShape(Capsule())
                .overlay(
                    Capsule()
                        .stroke(
                            isSelected ? DS.accent.opacity(0.35) : Color.gray.opacity(0.15),
                            lineWidth: isSelected ? 1.5 : 1
                        )
                )
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}

private struct AttractionRow: View {
    let attraction: Attraction
    let language: Language

    var body: some View {
        HStack(spacing: 12) {
            if let fname = attraction.primaryPhotoFilename {
                BundleImage(filename: fname)
                    .frame(width: 64, height: 64)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.black.opacity(0.06), lineWidth: 1)
                    )
                    .accessibilityHidden(true)
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.gray.opacity(0.25))
                    .frame(width: 64, height: 64)
            }

            VStack(alignment: .leading, spacing: 4) {
                Text(attraction.name.text(for: language))
                    .font(.headline)
                    .lineLimit(1)
                    .accessibilityLabel(attraction.name.text(for: language))

                Text(attraction.summary.text(for: language))
                    .font(.subheadline)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)

                HStack(spacing: 6) {
                    Image(systemName: "star.fill")
                        .foregroundStyle(.yellow)
                    Text(String(format: "%.1f", attraction.rating))
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                        .accessibilityLabel("\(LocalizationService.t("Rating", language)): \(String(format: "%.1f", attraction.rating))")
                }
            }
            Spacer()
            Image(systemName: "chevron.right")
                .foregroundStyle(.tertiary)
        }
        .padding(.vertical, 6)
    }
}

private struct AttractionCard: View {
    let attraction: Attraction
    let language: Language

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            if let fname = attraction.primaryPhotoFilename {
                BundleImage(filename: fname)
                    .frame(height: 120)
                    .clipShape(RoundedRectangle(cornerRadius: 8))
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.black.opacity(0.06), lineWidth: 1)
                    )
                    .accessibilityHidden(true)
            } else {
                RoundedRectangle(cornerRadius: 8)
                    .fill(.gray.opacity(0.25))
                    .frame(height: 120)
            }

            Text(attraction.name.text(for: language))
                .font(.headline)
                .lineLimit(1)

            Text(attraction.summary.text(for: language))
                .font(.caption)
                .foregroundStyle(.secondary)
                .lineLimit(2)

            HStack(spacing: 6) {
                Image(systemName: "star.fill")
                    .foregroundStyle(.yellow)
                Text(String(format: "%.1f", attraction.rating))
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
        .padding(8)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        .overlay(
            RoundedRectangle(cornerRadius: DS.corner)
                .stroke(Color.gray.opacity(0.12), lineWidth: 1)
        )
    }
}
