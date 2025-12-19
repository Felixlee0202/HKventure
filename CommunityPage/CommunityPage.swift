//
//  CommunityPage.swift
//  HKventure
//

import SwiftUI
import SwiftData
import Foundation
import UIKit

// Use stable identity to help ForEach type-checking
private struct DayGroup: Identifiable {
    let dayKey: Date
    let title: String
    let items: [TripItem]
    var id: Date { dayKey }
}

struct CommunityPage: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context

    @Query(sort: [SortDescriptor(\CommunityPost.createdAt, order: .reverse)])
    private var allPosts: [CommunityPost]

    @Query(sort: [SortDescriptor(\Trip.createdAt, order: .reverse)])
    private var trips: [Trip]

    @State private var isSeeding = false
    @State private var showCopiedBanner = false

    @State private var selectedTrip: Trip?
    @State private var selectedDay: Date? = nil

    @State private var activeConversation: ChatModels.Conversation?

    // Post detail sheet state
    @State private var detailPost: CommunityPost? = nil
    @State private var shareSheetPayload: SharePayload? = nil

    // Share My Trip sheet state
    @State private var showShareMyPlan = false
    @State private var planToShare: Trip? = nil

    enum FilterMode: String, CaseIterable, Identifiable {
        case all, featured
        var id: String { rawValue }
        var label: String { self == .all ? "All Trips" : "Featured" }
    }
    @State private var filter: FilterMode = .all

    private var posts: [CommunityPost] {
        switch filter {
        case .all: return allPosts
        case .featured: return allPosts.filter { $0.likeCount >= 10 }
        }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.white.ignoresSafeArea()
                if posts.isEmpty {
                    emptyState
                } else {
                    postList
                }
            }
            .navigationTitle("HKventure")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button {
                        Task { await seedIfNeeded(force: true) }
                    } label: {
                        Text("More Plans")
                            .font(.headline.weight(.semibold))
                    }
                    .tint(.primary)
                    .disabled(isSeeding)
                    .accessibilityIdentifier("communityMorePlansButton")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        if let first = trips.first {
                            planToShare = first
                        }
                        showShareMyPlan = true
                    } label: {
                        Label("Share My Trip", systemImage: "figure.wave")
                            .labelStyle(.titleAndIcon)
                            .font(.headline.weight(.semibold))
                    }
                    .tint(.accentColor)
                    .disabled(trips.isEmpty)
                    .accessibilityIdentifier("communityShareMyPlanButton")
                }
            }
            .overlay(alignment: .top) {
                if showCopiedBanner {
                    copiedBanner
                        .transition(.move(edge: .top).combined(with: .opacity))
                }
            }
        }
        .navigationDestination(item: Binding<ChatModels.Conversation?>(
            get: { activeConversation },
            set: { activeConversation = $0 }
        )) { convo in
            ConversationView(conversation: convo)
        }
        .sheet(item: $detailPost) { post in
            PostDetailSheet(
                post: post,
                appLanguage: app.language,
                likeAction: { like(post) },
                copyAction: {
                    // handled inside sheet via modal (start-date picker)
                },
                shareAction: { payload in
                    shareSheetPayload = payload
                },
                authorTapped: { author in
                    Task { await openChat(with: author) }
                },
                onCopyWithStartDate: { startDate in
                    // Perform the copy with chosen start date
                    let copied = copyTrip(post.trip, startOn: startDate)
                    UserDefaults.standard.set(copied.id.uuidString, forKey: "copiedTripID")
                    UserDefaults.standard.set(false, forKey: "plannerEnabled")
                    withAnimation { showCopiedBanner = true }
                    DispatchQueue.main.asyncAfter(deadline: .now() + 1.4) {
                        withAnimation { showCopiedBanner = false }
                    }
                }
            )
            .presentationDetents([.medium, .large])
        }
        .sheet(item: $shareSheetPayload) { payload in
            ShareSheet(activityItems: payload.items, applicationActivities: nil)
                .presentationDetents([.medium, .large])
        }
        .sheet(isPresented: $showShareMyPlan) {
            ShareMyPlanSheet(
                trips: trips,
                initialSelection: planToShare,
                appLanguage: app.language,
                onCancel: { showShareMyPlan = false },
                onShare: { trip, author in
                    // Post exactly the same trip user selected
                    publishTripToCommunity(trip: trip, author: author)
                    showShareMyPlan = false
                },
                onWriteAndShare: { draft, author in
                    // Create a trip that exactly mirrors the draft text
                    let created = createTripFromDraftFaithfully(draft)
                    publishTripToCommunity(trip: created, author: author)
                    showShareMyPlan = false
                }
            )
            .presentationDetents([.medium, .large])
        }
        .preferredColorScheme(.light)
        .onAppear {
            Task { @MainActor in
                Attraction.migrateCategoriesIfNeeded(context: context)
                Attraction.seedIfNeeded(context: context)
                await seedIfNeeded()
                await insertSingleDummyPost()
            }
            if selectedTrip == nil { selectedTrip = trips.first }
            if let t = selectedTrip, selectedDay == nil {
                selectedDay = Calendar.current.startOfDay(for: max(t.startDate, Date()))
            }
        }
        .onChange(of: trips) { _, newTrips in
            if let sel = selectedTrip, !newTrips.contains(where: { $0.id == sel.id }) {
                selectedTrip = newTrips.first
                if let t = selectedTrip {
                    selectedDay = Calendar.current.startOfDay(for: max(t.startDate, Date()))
                }
            } else if selectedTrip == nil {
                selectedTrip = newTrips.first
                if let t = selectedTrip {
                    selectedDay = Calendar.current.startOfDay(for: max(t.startDate, Date()))
                }
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 16) {
            ContentUnavailableView(
                LocalizationService.t("community.empty", app.language),
                systemImage: "person.2.badge.gearshape",
                description: Text(LocalizationService.t("community.empty.desc", app.language))
            )
            .tint(.secondary)
        }
        .padding(.horizontal)
    }

    private var postList: some View {
        ScrollView {
            VStack(spacing: 12) {
                FilterHeader(filter: $filter)

                LazyVStack(spacing: 14) {
                    ForEach(posts) { post in
                        CommunityPostCardV2(
                            post: post,
                            appLanguage: app.language,
                            likeAction: { like(post) },
                            copyAction: {
                                // Open detail to let user pick a start date before copying
                                detailPost = post
                            },
                            authorTapped: { author in
                                Task { await openChat(with: author) }
                            },
                            openDetail: { detailPost = post },
                            shareTapped: {
                                shareSheetPayload = SharePayload(items: CommunityShareFormatter.shareItems(for: post.trip, language: app.language, in: context))
                            }
                        )
                        .padding(.horizontal, 12)
                    }
                }
                .padding(.vertical, 8)
            }
            .padding(.top, 8)
        }
        .background(Color.white)
    }

    private var copiedBanner: some View {
        Text(LocalizationService.t("Copied", app.language))
            .font(.callout.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(.ultraThinMaterial, in: Capsule())
            .padding(.top, 8)
    }

    private func currentAuthor() -> String {
        if let name = UserDefaults.standard.string(forKey: "displayName")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }
        return LocalizationService.t("You", app.language)
    }

    private func like(_ post: CommunityPost) {
        post.likeCount += 1
        do { try context.save() } catch { print("Like save error:", error) }
    }

    private func publishTripToCommunity(trip: Trip, author: String) {
        let cleanAuthor = author.trimmingCharacters(in: .whitespacesAndNewlines)
        let authorName = cleanAuthor.isEmpty ? currentAuthor() : cleanAuthor

        // Important: post references the exact Trip instance supplied.
        let post = CommunityPost(author: authorName, likeCount: 0, comments: [], trip: trip)
        post.createdAt = Date()
        context.insert(post)

        do {
            try context.save()
        } catch {
            print("Publish trip save error:", error.localizedDescription)
        }
    }

    // MARK: Faithful draft -> Trip conversion (no randomization)
    private func createTripFromDraftFaithfully(_ draft: WritePlanDraft) -> Trip {
        let title = draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ? "My Trip" : draft.title
        let start = Calendar.current.startOfDay(for: draft.startDate)
        let end = Calendar.current.startOfDay(for: draft.endDate)
        let companions = draft.companions
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        let trip = Trip(title: title, startDate: start, endDate: max(start, end), companions: companions)
        context.insert(trip)

        let lines: [String] = draft.itinerary
            .replacingOccurrences(of: "\r\n", with: "\n")
            .components(separatedBy: .newlines)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var dayCursor = start
        var itemIndex = 0

        let timeFormatter = DateFormatter()
        timeFormatter.dateFormat = "HH:mm"

        for rawLine in lines {
            let line = rawLine

            // Day change: "Day N"
            if line.lowercased().hasPrefix("day ") {
                if let num = Int(line.dropFirst(4).trimmingCharacters(in: .whitespaces)) {
                    dayCursor = Calendar.current.date(byAdding: .day, value: max(0, num - 1), to: start) ?? dayCursor
                    continue
                }
            } else if let explicitDate = parseDateLine(line) {
                // Explicit date line
                dayCursor = Calendar.current.startOfDay(for: explicitDate)
                continue
            }

            // Extract time if present
            var timeComps: DateComponents? = nil
            var nameAndMemo = line

            if line.count >= 5, line[line.index(line.startIndex, offsetBy: 2)] == ":" {
                let timePart = String(line.prefix(5))
                if let date = timeFormatter.date(from: timePart) {
                    let comps = Calendar.current.dateComponents([.hour, .minute], from: date)
                    timeComps = comps
                    nameAndMemo = String(line.dropFirst(6)).trimmingCharacters(in: .whitespaces)
                }
            }

            // Split name and memo on em-dash "—" (keep memo exactly)
            let parts: [String] = nameAndMemo
                .split(separator: "—", maxSplits: 1, omittingEmptySubsequences: false)
                .map { String($0).trimmingCharacters(in: .whitespaces) }

            let typedName: String = parts.first ?? ""
            let memo: String? = {
                if parts.count > 1 {
                    let m = parts[1].trimmingCharacters(in: .whitespaces)
                    return m.isEmpty ? nil : m
                }
                return nil
            }()

            // Match typedName to an Attraction if possible
            let attractionID: UUID = matchAttractionID(forTypedName: typedName) ?? ensureAtLeastOneAttraction()

            // Compute time
            var time = dayCursor
            if let comps = timeComps {
                time = Calendar.current.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0, second: 0, of: dayCursor) ?? dayCursor
            } else {
                // Default slots, deterministic based on order in day
                let defaults = [(9,0),(11,30),(14,0),(16,30),(19,0)]
                let pair = defaults[itemIndex % defaults.count]
                time = Calendar.current.date(bySettingHour: pair.0, minute: pair.1, second: 0, of: dayCursor) ?? dayCursor
            }
            itemIndex += 1

            let item = TripItem(tripID: trip.id, attractionID: attractionID, day: dayCursor, time: time, memo: memo)
            trip.items.append(item)
            context.insert(item)
        }

        do { try context.save() } catch { print("Create trip from draft save error:", error) }
        return trip
    }

    // Old helper kept for existing behavior elsewhere (not used for posting drafts anymore)
    private func createTripFromDraft(_ draft: WritePlanDraft) -> Trip {
        // Delegate to faithful version to keep behavior consistent
        return createTripFromDraftFaithfully(draft)
    }

    // Attempts to match a typed attraction name to an Attraction in any supported language.
    private func matchAttractionID(forTypedName typed: String) -> UUID? {
        let q = normalized(typed)
        guard !q.isEmpty else { return nil }

        // Fetch a reasonable pool up-front (rated first to favor popular)
        let d = FetchDescriptor<Attraction>(sortBy: [SortDescriptor(\Attraction.rating, order: .reverse)])
        let all = (try? context.fetch(d)) ?? []

        // Build normalized name set for each attraction
        func normalizedNames(_ a: Attraction) -> [String] {
            var res: [String] = []
            res.append(normalized(a.name.en))
            if let zh = a.name.zh { res.append(normalized(zh)) }
            if let es = a.name.es { res.append(normalized(es)) }
            if let fr = a.name.fr { res.append(normalized(fr)) }
            if let de = a.name.de { res.append(normalized(de)) }
            return Array(Set(res.filter { !$0.isEmpty }))
        }

        // Exact normalized match first
        for a in all {
            if normalizedNames(a).contains(q) { return a.id }
        }
        // Contains match as fallback
        for a in all {
            if normalizedNames(a).contains(where: { q.contains($0) || $0.contains(q) }) { return a.id }
        }
        return nil
    }

    private func normalized(_ s: String) -> String {
        s
            .folding(options: .diacriticInsensitive, locale: .current)
            .lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "’", with: "'")
            .replacingOccurrences(of: "–", with: "-")
            .replacingOccurrences(of: "—", with: "-")
            .replacingOccurrences(of: "·", with: " ")
            .replacingOccurrences(of: "•", with: " ")
            .replacingOccurrences(of: "•", with: " ")
    }

    private func parseDateLine(_ line: String) -> Date? {
        let trimmed = line.trimmingCharacters(in: .whitespacesAndNewlines)
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        return formatter.date(from: trimmed)
    }

    // New variant: copy and align to a chosen start date
    @discardableResult
    private func copyTrip(_ source: Trip, startOn newStartDate: Date) -> Trip {
        let cal = Calendar.current
        let newStart = cal.startOfDay(for: newStartDate)
        let daysSpan = max(0, cal.dateComponents([.day], from: cal.startOfDay(for: source.startDate), to: cal.startOfDay(for: source.endDate)).day ?? 0)
        let newEnd = cal.date(byAdding: .day, value: daysSpan, to: newStart) ?? newStart

        let copy = Trip(
            title: source.title + " (Copy)",
            startDate: newStart,
            endDate: newEnd,
            companions: source.companions
        )
        context.insert(copy)

        let sourceStart = cal.startOfDay(for: source.startDate)

        for it in source.items.sorted(by: { $0.time < $1.time }) {
            let sourceDayStart = cal.startOfDay(for: it.day)
            let dayOffset = cal.dateComponents([.day], from: sourceStart, to: sourceDayStart).day ?? 0
            let targetDay = cal.date(byAdding: .day, value: dayOffset, to: newStart) ?? newStart
            let comps = cal.dateComponents([.hour, .minute, .second], from: it.time)
            let newTime = cal.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0, second: comps.second ?? 0, of: targetDay) ?? targetDay

            let ni = TripItem(tripID: copy.id, attractionID: it.attractionID, day: targetDay, time: newTime, memo: it.memo)
            copy.items.append(ni)
            context.insert(ni)
        }

        do { try context.save() } catch { print("Copy trip save error:", error) }
        return copy
    }

    // Back-compat method (keeps existing behavior)
    @discardableResult
    private func copyTrip(_ source: Trip, keepAbsoluteDates: Bool = true) -> Trip {
        if keepAbsoluteDates {
            let copy = Trip(
                title: source.title + " (Copy)",
                startDate: source.startDate,
                endDate: source.endDate,
                companions: source.companions
            )
            context.insert(copy)

            let cal = Calendar.current
            for it in source.items.sorted(by: { $0.time < $1.time }) {
                var newDay = it.day
                var newTime = it.time
                if !keepAbsoluteDates {
                    let offset = cal.dateComponents([.day], from: cal.startOfDay(for: source.startDate), to: cal.startOfDay(for: it.day)).day ?? 0
                    let base = cal.startOfDay(for: copy.startDate)
                    let computedDay = cal.date(byAdding: .day, value: offset, to: base) ?? base
                    newDay = computedDay
                    let comps = cal.dateComponents([.hour, .minute], from: it.time)
                    newTime = cal.date(bySettingHour: comps.hour ?? 9, minute: comps.minute ?? 0, second: 0, of: computedDay) ?? computedDay
                }
                let ni = TripItem(tripID: copy.id, attractionID: it.attractionID, day: newDay, time: newTime, memo: it.memo)
                copy.items.append(ni)
                context.insert(ni)
            }

            do { try context.save() } catch { print("Copy trip save error:", error) }
            return copy
        } else {
            // Delegate to new method with today as default start when shifting
            return copyTrip(source, startOn: Date())
        }
    }

    private func ensureAtLeastOneAttraction() -> UUID {
        let d = FetchDescriptor<Attraction>(sortBy: [SortDescriptor(\Attraction.rating, order: .reverse)])

        if let a = try? context.fetch(d).first {
            return a.id
        }

        Attraction.seedIfNeeded(context: context)
        Attraction.migrateCategoriesIfNeeded(context: context)

        if let a = try? context.fetch(d).first {
            return a.id
        }

        let placeholder = Attraction(
            name: .init(en: "Sample Spot", zh: "示例景點", es: "Lugar de muestra", fr: "Lieu d’exemple", de: "Beispielort"),
            summary: .init(
                en: "Placeholder attraction for demo.",
                zh: "用於演示的佔位景點。",
                es: "Atracción de marcador para demo.",
                fr: "Attraction fictive pour la démo。",
                de: "Platzhalter-Sehenswürdigkeit für la demo."
            ),
            category: .landmark,
            district: "Central & Western",
            transport: "MTR Central",
            latitude: 22.2819,
            longitude: 114.1589,
            photos: ["sample_1"],
            rating: 4.0
        )
        context.insert(placeholder)
        try? context.save()
        return placeholder.id
    }

    @MainActor
    private func insertSingleDummyPost() async {
        if let count = try? context.fetchCount(FetchDescriptor<CommunityPost>()), count > 0 {
            return
        }

        let cal = Calendar.current
        let start = cal.startOfDay(for: Date())

        let fetchA = FetchDescriptor<Attraction>(sortBy: [SortDescriptor(\Attraction.rating, order: .reverse)])
        var attractions = (try? context.fetch(fetchA)) ?? []
        if attractions.count < 3 {
            Attraction.seedIfNeeded(context: context)
            Attraction.migrateCategoriesIfNeeded(context: context)
            attractions = (try? context.fetch(fetchA)) ?? []
        }
        if attractions.isEmpty {
            _ = ensureAtLeastOneAttraction()
            attractions = (try? context.fetch(fetchA)) ?? []
        }

        let trip = Trip(
            title: "HK Highlights",
            startDate: start,
            endDate: start,
            companions: ["Mina", "Ken"]
        )
        context.insert(trip)

        let chosen = Array(attractions.prefix(3))
        let ids: [UUID] = chosen.isEmpty ? [ensureAtLeastOneAttraction()] : chosen.map { $0.id }
        let hours = [10, 13, 16]
        for (idx, hour) in hours.enumerated() {
            let time = cal.date(bySettingHour: hour, minute: 0, second: 0, of: start) ?? start
            let attractionID = ids[min(idx, ids.count - 1)]
            let item = TripItem(
                tripID: trip.id,
                attractionID: attractionID,
                day: start,
                time: time,
                memo: idx == 0 ? "Kickoff stop" : nil
            )
            trip.items.append(item)
            context.insert(item)
        }

        let post = CommunityPost(
            author: "HKventure Team",
            likeCount: 12,
            comments: ["Luca: Looks great!"],
            trip: trip
        )
        post.createdAt = Date()
        context.insert(post)

        try? context.save()
    }

    @MainActor
    private func seedIfNeeded(force: Bool = false) async {
        if isSeeding { return }
        isSeeding = true
        defer { isSeeding = false }

        if !force && !allPosts.isEmpty { return }

        if force && !allPosts.isEmpty {
            for p in allPosts { context.delete(p) }
            let allTrips = (try? context.fetch(FetchDescriptor<Trip>())) ?? []
            for t in allTrips { context.delete(t) }
            try? context.save()
        }

        let cal = Calendar.current
        let today = cal.startOfDay(for: Date())

        var attractionIDs: [UUID] = {
            let d = FetchDescriptor<Attraction>(sortBy: [SortDescriptor(\Attraction.rating, order: .reverse)])
            return ((try? context.fetch(d)) ?? []).map { $0.id }
        }()

        if attractionIDs.isEmpty {
            let id = ensureAtLeastOneAttraction()
            attractionIDs = [id]
        }

        func pickAttractionID(_ i: Int) -> UUID { attractionIDs[abs(i) % attractionIDs.count] }

        func tripTitle(_ i: Int) -> String {
            let titles = [
                "Hidden Gems Walk","Classic Sights Sprint","Night Market Crawl","Family Fun Day",
                "Art & Culture Stroll","Seaside Snacks Tour","Photo Spots Marathon","Rainy Day Plan",
                "Budget Explorer","Coffee Shop Hopping","Temple & Heritage Loop","Skyline Highlights"
            ]
            return titles[i % titles.count]
        }

        let names = ["Mina","Ken","Ava","Leo","Jas","Andy","Miki","Ty","Noah","Ivy","Zoe","Ryan","Hugo","Elle","Kai"]
        func randomCompanions() -> [String] {
            let count = Int.random(in: 0...3)
            var pool = names.shuffled()
            return (0..<count).compactMap { _ in pool.isEmpty ? nil : pool.removeFirst() }
        }

        func makeTrip(title: String, startOffsetDays: Int, durationDays: Int, companions: [String]) -> Trip {
            let start = cal.date(byAdding: .day, value: startOffsetDays, to: today) ?? today
            let end = cal.date(byAdding: .day, value: max(0, durationDays - 1), to: start) ?? start
            let t = Trip(title: title, startDate: start, endDate: end, companions: companions)
            context.insert(t)
            return t
        }

        func addItem(to trip: Trip, dayOffset: Int, hour: Int, minute: Int, attractionIndex: Int, memo: String? = nil) {
            let day = cal.date(byAdding: .day, value: dayOffset, to: trip.startDate) ?? trip.startDate
            let time = cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
            let item = TripItem(tripID: trip.id, attractionID: pickAttractionID(attractionIndex), day: day, time: time, memo: memo)
            trip.items.append(item)
            context.insert(item)
        }

        // One fixed 2-day sample
        let t1 = makeTrip(title: "3‑Day Foodie Weekend", startOffsetDays: 0, durationDays: 2, companions: ["Mina", "Ken"])
        addItem(to: t1, dayOffset: 0, hour: 9,  minute: 30, attractionIndex: 7,  memo: "Dim sum")
        addItem(to: t1, dayOffset: 0, hour: 11, minute: 0,  attractionIndex: 1,  memo: "Mid-Levels")
        addItem(to: t1, dayOffset: 0, hour: 18, minute: 30, attractionIndex: 4,  memo: "Temple Street")
        addItem(to: t1, dayOffset: 1, hour: 10, minute: 0,  attractionIndex: 0,  memo: "Tai Cheong")
        addItem(to: t1, dayOffset: 1, hour: 14, minute: 30, attractionIndex: 10, memo: "Ladies Market")
        let p1 = CommunityPost(author: "Sarah Chen", likeCount: 18, comments: ["Luca: Adding this route!", "Wei: Great picks."], trip: t1)
        p1.createdAt = Date()
        context.insert(p1)

        // Mix of durations, including 1-day
        let postCount = 10
        for i in 0..<postCount {
            let days = [0, 1, 2, 3, 1, 2, 3, 1,4,5,1,0].randomElement() ?? 1 // bias to include plenty of 1-day trips
            let startOffset = Int.random(in: -4...3)
            let companions = randomCompanions()
            let title = tripTitle(i)

            let trip = makeTrip(title: title, startOffsetDays: startOffset, durationDays: days, companions: companions)

            var poolIDs = attractionIDs.shuffled()
            if poolIDs.isEmpty {
                poolIDs = [ensureAtLeastOneAttraction()]
            }

            // Items per day: 2-4 for variety; fewer for 1-day is fine
            let itemsPerDay = (days == 1) ? Int.random(in: 1...3) : 5

            trip.randomizeItems(
                attractionIDs: poolIDs,
                itemsPerDay: itemsPerDay,
                startHourRange: 9...11,
                middayHourRange: 11...14,
                afternoonHourRange: 14...19,
                minuteOptions: [0, 10, 20, 30, 40, 50],
                allowSameDayClashes: false,
                memoChance: 0.25
            )
            context.insertAll(trip.items)

            let authors = ["Alex Wong","Jamie Li","Carlos Ng","Priya Shah","Tomoko S.","Aaron Choi","Nadia K.","Marco F.","Elena T.","Ravi P."]
            let author = authors[i % authors.count]
            let likes = Int.random(in: 3...42)
            let comments: [String] = []
            let post = CommunityPost(author: author, likeCount: likes, comments: comments, trip: trip)
            post.createdAt = Calendar.current.date(byAdding: .hour, value: -i * 6, to: Date()) ?? Date()
            context.insert(post)
        }

        try? context.save()
        try? await Task.sleep(nanoseconds: 150_000_000)
    }

    private func openChat(with author: String) async {
        let me = currentAuthor()
        guard author != me else { return }
        do {
            let convo = try context.directConversation(between: me, and: author)
            await MainActor.run { activeConversation = convo }
        } catch {
            print("Open chat error:", error.localizedDescription)
        }
    }
}

// MARK: - Subviews

private struct FilterHeader: View {
    @Binding var filter: CommunityPage.FilterMode
    var body: some View {
        HStack(spacing: 14) {
            FilterChip(title: CommunityPage.FilterMode.all.label, isSelected: filter == .all) { filter = .all }
            FilterChip(title: CommunityPage.FilterMode.featured.label, isSelected: filter == .featured) { filter = .featured }
            Spacer(minLength: 0)
        }
        .padding(.horizontal, 12)
        .padding(.top, 4)
        .padding(.bottom, 4)
    }
}

private struct FilterChip: View {
    let title: String
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(isSelected ? .white : .primary)
                .padding(.horizontal, 16)
                .padding(.vertical, 10)
                .background(
                    RoundedRectangle(cornerRadius: 14, style: .continuous)
                        .fill(isSelected ? Color.accentColor : Color(white: 0.97))
                        .overlay(
                            RoundedRectangle(cornerRadius: 14, style: .continuous)
                                .stroke(Color.black.opacity(isSelected ? 0 : 0.08), lineWidth: 1)
                        )
                )
        }
        .buttonStyle(.plain)
    }
}

private struct CommunityPostCardV2: View {
    @Environment(\.modelContext) private var context

    let post: CommunityPost
    let appLanguage: Language
    let likeAction: () -> Void
    let copyAction: () -> Void
    let authorTapped: (String) -> Void

    // callbacks
    let openDetail: () -> Void
    let shareTapped: () -> Void

    private var trip: Trip { post.trip }

    private var isFeaturedToday: Bool {
        if post.likeCount >= 10 { return true }
        return deterministicDailyChance(id: post.id, probability: 0.25)
    }

    private func deterministicDailyChance(id: UUID, probability: Double) -> Bool {
        let cal = Calendar.current
        let comps = cal.dateComponents([.year, .month, .day], from: Date())
        let dayKey = String(format: "%04d%02d%02d", comps.year ?? 0, comps.month ?? 0, comps.day ?? 0)
        let seed = id.uuidString + "_" + dayKey
        var h: UInt64 = 1469598103934665603
        for b in seed.utf8 {
            h ^= UInt64(b)
            h &*= 1099511628211
        }
        let normalized = Double(h % 10_000) / 10_000.0
        let p = max(0, min(1, probability))
        return normalized < p
    }

    private var dayCount: Int {
        let cal = Calendar.current
        let comp = cal.dateComponents([.day], from: cal.startOfDay(for: trip.startDate), to: cal.startOfDay(for: trip.endDate)).day ?? 0
        return max(1, comp + 1)
    }
    private var locationCount: Int { Set(trip.items.map { $0.attractionID }).count }
    private var companionCount: Int { max(1, trip.companions.count) }

    private var dayGroups: [DayGroup] {
        let cal = Calendar.current
        let grouped: [Date: [TripItem]] = Dictionary(grouping: trip.items) { cal.startOfDay(for: $0.day) }
        let sortedDays = grouped.keys.sorted()
        var result: [DayGroup] = []
        result.reserveCapacity(sortedDays.count)
        for (idx, day) in sortedDays.enumerated() {
            let items = (grouped[day] ?? []).sorted { $0.time < $1.time }
            result.append(DayGroup(dayKey: day, title: "Day \(idx + 1)", items: items))
        }
        return result
    }

    private func attractionName(for id: UUID) -> String {
        let desc = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        if let a = try? context.fetch(desc).first {
            return a.name.text(for: appLanguage)
        }
        return LocalizationService.t("Attraction", appLanguage)
    }

    private var statsRow: some View {
        TripStatsRow(dayCount: dayCount, locationCount: locationCount, companionCount: companionCount)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 12) {
                Button { authorTapped(post.author) } label: {
                    InitialsAvatar(name: post.author, size: 36)
                }
                .buttonStyle(.plain)

                VStack(alignment: .leading, spacing: 2) {
                    Button { authorTapped(post.author) } label: {
                        Text(post.author.isEmpty ? "Someone" : post.author)
                            .foregroundStyle(.primary)
                            .font(.headline.weight(.semibold))
                            .underline(false)
                    }
                    .buttonStyle(.plain)

                    Text("\(trip.startDate.short()) – \(trip.endDate.short())")
                        .foregroundStyle(.secondary)
                        .font(.caption)
                }
                Spacer()
                if isFeaturedToday { Pill(text: "Featured") }
            }

            Text(trip.title)
                .foregroundStyle(.primary)
                .font(.title2.weight(.bold))
                .fixedSize(horizontal: false, vertical: true)

            statsRow

            VStack(spacing: 10) {
                let groups = dayGroups
                ForEach(0..<groups.count, id: \.self) { i in
                    let group = groups[i]
                    DaySection(title: group.title, items: group.items, language: appLanguage)
                }
            }

            HStack(spacing: 16) {
                Button(action: likeAction) { Label("\(post.likeCount)", systemImage: "hand.thumbsup.fill") }
                Button(action: copyAction) { Label(LocalizationService.t("Copy", appLanguage), systemImage: "doc.on.doc") }
                Button(action: openDetail) { Label(LocalizationService.t("Details", appLanguage), systemImage: "rectangle.and.text.magnifyingglass") }
                Button(action: shareTapped) { Label(LocalizationService.t("Share", appLanguage), systemImage: "square.and.arrow.up") }
            }
            .font(.subheadline.weight(.semibold))
            .buttonStyle(.borderless)
            .tint(.accentColor)
            .foregroundStyle(.primary)
        }
        .padding(14)
        .background(
            RoundedRectangle(cornerRadius: 22, style: .continuous)
                .fill(Color(white: 0.98))
                .overlay(
                    RoundedRectangle(cornerRadius: 22, style: .continuous)
                        .stroke(Color.black.opacity(0.08), lineWidth: 1)
                )
        )
    }
}

private struct TripStatsRow: View {
    let dayCount: Int
    let locationCount: Int
    let companionCount: Int
    var body: some View {
        HStack(spacing: 18) {
            Label("\(dayCount) days", systemImage: "clock")
            Label("\(locationCount) locations", systemImage: "mappin.and.ellipse")
            Label("\(companionCount)", systemImage: "person.2")
        }
        .font(.subheadline)
        .foregroundStyle(.secondary)
    }
}

// MARK: - DaySection

private struct DaySection: View {
    @Environment(\.modelContext) private var context
    let title: String
    let items: [TripItem]
    let language: Language

    var onAttractionTapped: ((Attraction) -> Void)? = nil

    private func fetchAttraction(for id: UUID) -> Attraction? {
        let desc = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        return try? context.fetch(desc).first
    }

    private func attractionName(for id: UUID) -> String {
        if let a = fetchAttraction(for: id) {
            return a.name.text(for: language)
        }
        return LocalizationService.t("Attraction", language)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.headline.weight(.semibold))
                .foregroundStyle(.primary)
            VStack(spacing: 8) {
                ForEach(items, id: \.id) { item in
                    Button {
                        if let a = fetchAttraction(for: item.attractionID) {
                            onAttractionTapped?(a)
                        }
                    } label: {
                        HStack(spacing: 12) {
                            Text(item.time.formatted(date: .omitted, time: .shortened))
                                .monospacedDigit()
                                .font(.body.weight(.medium))
                                .foregroundStyle(.secondary)
                                .frame(width: 56, alignment: .leading)
                            Image(systemName: "mappin.and.ellipse")
                                .foregroundStyle(.secondary)
                            Text(attractionName(for: item.attractionID))
                                .foregroundStyle(.primary)
                                .lineLimit(1)
                            Spacer(minLength: 0)
                            Image(systemName: "chevron.right")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.tertiary)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(Text(attractionName(for: item.attractionID)))
                }
            }
            .padding(10)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color(white: 0.97))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .stroke(Color.black.opacity(0.06), lineWidth: 1)
                    )
            )
        }
    }
}

// MARK: - Initials avatar + Pill

private struct InitialsAvatar: View {
    let name: String
    var size: CGFloat = 36

    private var initials: String {
        let parts = name.split(whereSeparator: { $0.isWhitespace }).prefix(2)
        let chars = parts.compactMap { $0.first }
        switch chars.count {
        case 0: return "SC"
        case 1: return String(chars[0]).uppercased()
        default: return String(chars[0]).uppercased() + String(chars[1]).uppercased()
        }
    }

    var body: some View {
        ZStack {
            Circle().fill(Color(white: 0.95))
            Text(initials)
                .foregroundStyle(.primary)
                .font(.system(size: size * 0.38, weight: .semibold, design: .rounded))
        }
        .frame(width: size, height: size)
        .overlay(
            Circle().stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
    }
}

private struct Pill: View {
    let text: String
    var body: some View {
        Text(text)
            .font(.caption.weight(.semibold))
            .foregroundStyle(.white)
            .padding(.horizontal, 10)
            .padding(.vertical, 6)
            .background(Capsule().fill(Color.accentColor))
    }
}

// MARK: - Updated Post Detail UI (Sheet)

private struct PostDetailSheet: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context

    let post: CommunityPost
    let appLanguage: Language

    let likeAction: () -> Void
    let copyAction: () -> Void
    let shareAction: (SharePayload) -> Void
    let authorTapped: (String) -> Void

    // New: callback to perform copy with selected start date
    let onCopyWithStartDate: (Date) -> Void

    @State private var selectedAttraction: Attraction? = nil
    @State private var showCopyPicker = false
    @State private var chosenStartDate: Date = Calendar.current.startOfDay(for: Date())

    private var trip: Trip { post.trip }

    private var dayGroups: [DayGroup] {
        let cal = Calendar.current
        let grouped: [Date: [TripItem]] = Dictionary(grouping: trip.items) { cal.startOfDay(for: $0.day) }
        let days = grouped.keys.sorted()
        return days.enumerated().map { (idx, day) in
            let items = (grouped[day] ?? []).sorted { $0.time < $1.time }
            return DayGroup(dayKey: day, title: "Day \(idx + 1)", items: items)
        }
    }

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    HStack(spacing: 12) {
                        Button { authorTapped(post.author) } label: {
                            InitialsAvatar(name: post.author, size: 40)
                        }.buttonStyle(.plain)
                        VStack(alignment: .leading, spacing: 4) {
                            Text(trip.title)
                                .font(.title3.weight(.bold))
                            Text("\(trip.startDate.short()) – \(trip.endDate.short())")
                                .font(.footnote)
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                    }

                    TripStatsRow(
                        dayCount: {
                            let cal = Calendar.current
                            let comp = cal.dateComponents([.day], from: cal.startOfDay(for: trip.startDate), to: cal.startOfDay(for: trip.endDate)).day ?? 0
                            return max(1, comp + 1)
                        }(),
                        locationCount: { Set(trip.items.map { $0.attractionID }).count }(),
                        companionCount: { max(1, trip.companions.count) }()
                    )

                    ItineraryList(dayGroups: dayGroups.map { ($0.title, $0.items) }, appLanguage: appLanguage) { attraction in
                        selectedAttraction = attraction
                    }
                }
                .padding(16)
            }
            .toolbar {
                ToolbarItemGroup(placement: .bottomBar) {
                    Button(action: likeAction) {
                        Label("\(post.likeCount)", systemImage: "hand.thumbsup.fill")
                    }
                    Spacer()
                    Button {
                        // Open date picker sheet
                        chosenStartDate = Calendar.current.startOfDay(for: Date())
                        showCopyPicker = true
                    } label: {
                        Label(LocalizationService.t("Copy to Planner", appLanguage), systemImage: "square.and.arrow.down")
                    }
                    Button {
                        let items = CommunityShareFormatter.shareItems(for: trip, language: appLanguage, in: context)
                        shareAction(SharePayload(items: items))
                    } label: {
                        Label(LocalizationService.t("Share", appLanguage), systemImage: "square.and.arrow.up")
                    }
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button(LocalizationService.t("Done", appLanguage)) { dismiss() }
                }
            }
            .sheet(isPresented: $showCopyPicker) {
                CopyStartDateSheet(
                    originalTrip: trip,
                    initialStart: Calendar.current.startOfDay(for: Date()),
                    onCancel: { showCopyPicker = false },
                    onConfirm: { picked in
                        onCopyWithStartDate(picked)
                        showCopyPicker = false
                    }
                )
                .presentationDetents([.medium])
            }
            .navigationTitle(LocalizationService.t("Trip Details", appLanguage))
            .navigationBarTitleDisplayMode(.inline)
            .navigationDestination(item: Binding<Attraction?>(
                get: { selectedAttraction },
                set: { selectedAttraction = $0 }
            )) { attraction in
                AttractionDetailView(attraction: attraction)
            }
        }
    }
}

private struct CopyStartDateSheet: View {
    let originalTrip: Trip
    let initialStart: Date
    let onCancel: () -> Void
    let onConfirm: (Date) -> Void

    @State private var startDate: Date

    init(originalTrip: Trip, initialStart: Date, onCancel: @escaping () -> Void, onConfirm: @escaping (Date) -> Void) {
        self.originalTrip = originalTrip
        self.initialStart = initialStart
        self.onCancel = onCancel
        self.onConfirm = onConfirm
        _startDate = State(initialValue: Calendar.current.startOfDay(for: initialStart))
    }

    var body: some View {
        NavigationStack {
            Form {
                Section(header: Text("Choose start date")) {
                    DatePicker("Start Date", selection: $startDate, displayedComponents: .date)
                }
                Section {
                    let days = max(1, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: originalTrip.startDate), to: Calendar.current.startOfDay(for: originalTrip.endDate)).day ?? 0) + 1
                    Label("\(days) day\(days > 1 ? "s" : "") • \(originalTrip.items.count) stops", systemImage: "calendar")
                        .foregroundStyle(.secondary)
                }
            }
            .navigationTitle("Copy Trip")
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { onCancel() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Add to Planner") { onConfirm(startDate) }
                }
            }
        }
    }
}

private struct ItineraryList: View {
    let dayGroups: [(title: String, items: [TripItem])]
    let appLanguage: Language
    let onAttractionTapped: (Attraction) -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ForEach(Array(dayGroups.enumerated()), id: \.offset) { (_, group) in
                DaySection(
                    title: group.title,
                    items: group.items,
                    language: appLanguage,
                    onAttractionTapped: onAttractionTapped
                )
            }
        }
    }
}

// MARK: - Share My Plan Sheet (with "Write your own" option)

private struct ShareMyPlanSheet: View {
    @Environment(\.dismiss) private var dismiss

    let trips: [Trip]
    let initialSelection: Trip?
    let appLanguage: Language
    let onCancel: () -> Void
    let onShare: (Trip, String) -> Void
    let onWriteAndShare: (WritePlanDraft, String) -> Void

    enum Mode: String, CaseIterable, Identifiable {
        case existing = "Use Existing Trip"
        case write = "Write a New Plan"
        var id: String { rawValue }
    }

    @State private var mode: Mode = .existing
    @State private var selectedTripID: UUID?
    @State private var authorName: String = ""
    @State private var draft = WritePlanDraft()

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    Picker("Mode", selection: $mode) {
                        ForEach(Mode.allCases) { m in
                            Text(m.rawValue).tag(m)
                        }
                    }
                    .pickerStyle(.segmented)
                }

                if mode == .existing {
                    Section(header: Text(LocalizationService.t("Choose a plan", appLanguage))) {
                        Picker(LocalizationService.t("Trip", appLanguage), selection: $selectedTripID) {
                            ForEach(trips, id: \.id) { t in
                                Text(t.title).tag(Optional.some(t.id))
                            }
                        }
                    }
                    if let trip = trips.first(where: { $0.id == selectedTripID }) {
                        Section(header: Text(LocalizationService.t("Preview", appLanguage))) {
                            Text("\(trip.startDate.short()) – \(trip.endDate.short())")
                                .foregroundStyle(.secondary)
                            Text("\(trip.items.count) stops")
                                .foregroundStyle(.secondary)
                        }
                    }
                } else {
                    WritePlanEditor(draft: $draft)
                }

                Section(header: Text(LocalizationService.t("Your name", appLanguage))) {
                    TextField(LocalizationService.t("Display name", appLanguage), text: $authorName)
                        .textInputAutocapitalization(.words)
                }
            }
            .navigationTitle(LocalizationService.t("Share My Plan", appLanguage))
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(LocalizationService.t("Cancel", appLanguage)) {
                        onCancel()
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(LocalizationService.t("Share", appLanguage)) {
                        if mode == .existing {
                            guard let id = selectedTripID, let trip = trips.first(where: { $0.id == id }) else { return }
                            onShare(trip, authorName)
                        } else {
                            onWriteAndShare(draft, authorName)
                        }
                        dismiss()
                    }
                    .disabled(shareDisabled)
                }
            }
            .onAppear {
                if let initTrip = initialSelection {
                    selectedTripID = initTrip.id
                } else if let first = trips.first {
                    selectedTripID = first.id
                }
                if authorName.isEmpty,
                   let name = UserDefaults.standard.string(forKey: "displayName")?.trimmingCharacters(in: .whitespacesAndNewlines),
                   !name.isEmpty {
                    authorName = name
                }
                if draft.title.isEmpty {
                    draft.title = "My Trip"
                }
                if draft.endDate < draft.startDate {
                    draft.endDate = draft.startDate
                }
            }
        }
    }

    private var shareDisabled: Bool {
        switch mode {
        case .existing:
            return selectedTripID == nil
        case .write:
            return draft.title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }
    }
}

// Enhanced WritePlanEditor with time scroller and attraction filter
private struct WritePlanEditor: View {
    @Environment(\.modelContext) private var context
    @Binding var draft: WritePlanDraft

    @State private var addDayIndex: Int = 1
    @State private var addTime: Date = {
        var comps = DateComponents()
        comps.hour = 9; comps.minute = 0
        return Calendar.current.date(from: comps) ?? Date()
    }()

    @State private var memo: String = ""
    @State private var searchText: String = ""
    // Use AttractionCategory (public-facing) for filter controls
    @State private var selectedCategory: AttractionCategory? = nil
    @State private var selectedDistrict: String? = nil
    @State private var selectedAttraction: Attraction? = nil

    @State private var allAttractions: [Attraction] = []
    @State private var allDistricts: [String] = []

    var body: some View {
        Group {
            Section(header: Text("Plan Info")) {
                TextField("Title", text: $draft.title)
                DatePicker("Start Date", selection: $draft.startDate, displayedComponents: .date)
                DatePicker("End Date", selection: $draft.endDate, displayedComponents: .date)
                TextField("Companions (comma-separated)", text: $draft.companions)
            }

            builderSection

            Section(header: Text("Itinerary")) {
                TextEditor(text: $draft.itinerary)
                    .frame(minHeight: 140)
                    .font(.system(.body, design: .monospaced))
                    .foregroundStyle(.primary)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.black.opacity(0.08), lineWidth: 1)
                    )
                VStack(alignment: .leading, spacing: 6) {
                    Text("Tips:")
                        .font(.subheadline)
                        .fontWeight(.semibold)
                    Text("• Optional lines like: 09:30 Victoria Peak — Photo stop")
                    Text("• Use “Day 2” or a date (YYYY-MM-DD) to change day")
                }
                .foregroundStyle(.secondary)
                .font(.footnote)
            }
        }
        .onAppear(perform: loadAttractions)
    }

    private var builderSection: some View {
        Section(header: Text("Add a Stop")) {
            // Day picker (based on start/end day span)
            let totalDays = max(1, Calendar.current.dateComponents([.day], from: Calendar.current.startOfDay(for: draft.startDate), to: Calendar.current.startOfDay(for: draft.endDate)).day ?? 0) + 1
            Picker("Day", selection: $addDayIndex) {
                ForEach(1...totalDays, id: \.self) { i in
                    Text("Day \(i)").tag(i)
                }
            }

            // Time scroller (wheel style)
            DatePicker("Time", selection: $addTime, displayedComponents: .hourAndMinute)
                .datePickerStyle(.wheel)

            // Filters
            VStack(alignment: .leading, spacing: 8) {
                TextField("Search attractions", text: $searchText)
                    .textInputAutocapitalization(.words)
                HStack {
                    Menu {
                        Button("All Categories") { selectedCategory = nil }
                        Divider()
                        ForEach(AttractionCategory.allCases, id: \.self) { cat in
                            Button(cat.rawValue) { selectedCategory = cat }
                        }
                    } label: {
                        Label(selectedCategory == nil ? "Category: Any" : "Category: \(selectedCategory!.rawValue)", systemImage: "line.3.horizontal.decrease.circle")
                    }

                    Menu {
                        Button("All Districts") { selectedDistrict = nil }
                        Divider()
                        ForEach(allDistricts, id: \.self) { d in
                            Button(d) { selectedDistrict = d }
                        }
                    } label: {
                        Label(selectedDistrict == nil ? "District: Any" : "District: \(selectedDistrict!)", systemImage: "mappin.circle")
                    }
                }
                .labelStyle(.titleAndIcon)
                .font(.subheadline)
            }

            // Filtered list
            let filtered = filteredAttractions()
            if filtered.isEmpty {
                Text("No matching attractions").foregroundStyle(.secondary)
            } else {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 10) {
                        ForEach(filtered, id: \.id) { a in
                            Button {
                                selectedAttraction = a
                            } label: {
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(a.name.text(for: .en))
                                        .font(.subheadline.weight(.semibold))
                                        .lineLimit(1)
                                    Text(categoryLabel(for: a))
                                        .font(.caption2)
                                        .foregroundStyle(.secondary)
                                    Text(a.district)
                                        .font(.caption2)
                                        .foregroundStyle(.tertiary)
                                }
                                .padding(10)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(selectedAttraction?.id == a.id ? Color.accentColor.opacity(0.15) : Color(white: 0.96))
                                )
                                .overlay(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .stroke(selectedAttraction?.id == a.id ? Color.accentColor : Color.black.opacity(0.08), lineWidth: 1)
                                )
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }

            TextField("Memo (optional)", text: $memo)

            Button {
                addCurrentStopLine()
            } label: {
                Label("Add to Itinerary", systemImage: "plus.circle.fill")
                    .font(.headline.weight(.semibold))
            }
            .buttonStyle(.borderedProminent)
            .tint(.accentColor)
            .disabled(selectedAttraction == nil)

            if !draft.itinerary.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    Text("Preview")
                        .font(.subheadline.weight(.semibold))
                    ForEach(draft.itinerary.split(separator: "\n").map(String.init).filter { !$0.isEmpty }, id: \.self) { line in
                        HStack {
                            Text(line).lineLimit(1)
                            Spacer()
                            Button {
                                removeLine(line)
                            } label: {
                                Image(systemName: "trash")
                                    .foregroundStyle(.red)
                            }
                            .buttonStyle(.plain)
                        }
                        .font(.caption)
                        .padding(.vertical, 2)
                    }
                }
                .padding(.top, 8)
            }
        }
    }

    private func categoryLabel(for attraction: Attraction) -> String {
        switch attraction.category {
        case .landmark: return AttractionCategory.landmark.rawValue
        case .food: return AttractionCategory.food.rawValue
        case .shopping: return AttractionCategory.shopping.rawValue
        default:
            return AttractionCategory.culture.rawValue
        }
    }

    private func addCurrentStopLine() {
        guard let attraction = selectedAttraction else { return }
        let lines = draft.itinerary.split(separator: "\n").map(String.init)
        let hasDayLine = lines.contains { $0.lowercased() == "day \(addDayIndex)".lowercased() }
        var newText = draft.itinerary
        if !hasDayLine {
            if !newText.hasSuffix("\n") && !newText.isEmpty { newText.append("\n") }
            newText.append("Day \(addDayIndex)\n")
        }
        let timeStr = timeFormatter.string(from: addTime)
        let memoPart = memo.trimmingCharacters(in: .whitespacesAndNewlines)
        let line = memoPart.isEmpty ? "\(timeStr) \(attraction.name.text(for: .en))" : "\(timeStr) \(attraction.name.text(for: .en)) — \(memoPart)"
        if !newText.hasSuffix("\n") && !newText.isEmpty { newText.append("\n") }
        newText.append(line)
        draft.itinerary = newText
        memo = ""
    }

    private func removeLine(_ line: String) {
        let lines = draft.itinerary.split(separator: "\n").map(String.init)
        let kept = lines.filter { $0 != line }
        draft.itinerary = kept.joined(separator: "\n")
    }

    private var timeFormatter: DateFormatter {
        let f = DateFormatter()
        f.dateFormat = "HH:mm"
        return f
    }

    private func loadAttractions() {
        let d = FetchDescriptor<Attraction>(sortBy: [SortDescriptor(\Attraction.rating, order: .reverse)])
        allAttractions = (try? context.fetch(d)) ?? []
        let districts = Set(allAttractions.map { $0.district }.filter { !$0.trimmingCharacters(in: .whitespaces).isEmpty })
        allDistricts = Array(districts).sorted()
        if selectedAttraction == nil {
            selectedAttraction = allAttractions.first
        }
    }

    private func filteredAttractions() -> [Attraction] {
        var items = allAttractions
        if let cat = selectedCategory {
            let modelCat = cat.modelCategory
            items = items.filter { $0.category == modelCat }
        }
        if let dist = selectedDistrict {
            items = items.filter { $0.district == dist }
        }
        if !searchText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            let q = searchText.lowercased()
            items = items.filter {
                let en = $0.name.en.lowercased()
                let zh = ($0.name.zh ?? "").lowercased()
                let es = ($0.name.es ?? "").lowercased()
                let fr = ($0.name.fr ?? "").lowercased()
                let de = ($0.name.de ?? "").lowercased()
                return en.contains(q) || zh.contains(q) || es.contains(q) || fr.contains(q) || de.contains(q)
            }
        }
        return Array(items.prefix(30))
    }
}

private struct WritePlanDraft {
    var title: String = ""
    var startDate: Date = Calendar.current.startOfDay(for: Date())
    var endDate: Date = Calendar.current.startOfDay(for: Date())
    var companions: String = ""
    var itinerary: String = ""
}

// MARK: - Share support

private struct SharePayload: Identifiable {
    let id = UUID()
    let items: [Any]
}

private struct ShareSheet: UIViewControllerRepresentable, Identifiable {
    let id = UUID()
    var activityItems: [Any]
    var applicationActivities: [UIActivity]? = nil

    func makeUIViewController(context: Context) -> UIActivityViewController {
        UIActivityViewController(activityItems: activityItems, applicationActivities: applicationActivities)
    }
    func updateUIViewController(_ vc: UIActivityViewController, context: Context) {}
}

private enum CommunityShareFormatter {
    static func shareItems(for trip: Trip, language: Language, in context: ModelContext) -> [Any] {
        var lines: [String] = []
        lines.append("HKventure — \(trip.title)")
        lines.append(dateRange(trip))
        if !trip.companions.isEmpty {
            lines.append("With: " + trip.companions.joined(separator: ", "))
        }
        lines.append("")

        let cal = Calendar.current
        let grouped = Dictionary(grouping: trip.items) { cal.startOfDay(for: $0.day) }
        let days = grouped.keys.sorted()
        for (idx, day) in days.enumerated() {
            lines.append("Day \(idx + 1) — \(day.formatted(date: .abbreviated, time: .omitted))")
            let items = (grouped[day] ?? []).sorted { $0.time < $1.time }
            for item in items {
                let time = item.time.formatted(date: .omitted, time: .shortened)
                let name = attractionName(id: item.attractionID, language: language, in: context) ?? LocalizationService.t("Attraction", language)
                if let memo = item.memo, !memo.isEmpty {
                    lines.append("  • \(time)  \(name) — \(memo)")
                } else {
                    lines.append("  • \(time)  \(name)")
                }
            }
            lines.append("")
        }
        lines.append("Shared from HKventure")
        let text = lines.joined(separator: "\n")
        return [text]
    }

    private static func dateRange(_ trip: Trip) -> String {
        "\(trip.startDate.formatted(date: .abbreviated, time: .omitted)) – \(trip.endDate.formatted(date: .abbreviated, time: .omitted))"
    }

    private static func attractionName(id: UUID, language: Language, in context: ModelContext) -> String? {
        let d = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        return (try? context.fetch(d))?.first?.name.text(for: language)
    }
}

// MARK: - Randomize helpers

private extension Trip {
    func randomizeItems(
        attractionIDs: [UUID],
        itemsPerDay: Int = 3,
        startHourRange: ClosedRange<Int> = 8...12,
        middayHourRange: ClosedRange<Int> = 12...15,
        afternoonHourRange: ClosedRange<Int> = 15...20,
        minuteOptions: [Int] = [0, 15, 30, 45],
        allowSameDayClashes: Bool = false,
        memoChance: Double = 0.2
    ) {
        guard !attractionIDs.isEmpty else { return }
        items.removeAll()

        let cal = Calendar.current
        let daysSpan = max(1, cal.dateComponents([.day], from: cal.startOfDay(for: startDate), to: cal.startOfDay(for: endDate)).day ?? 0) + 1

        for d in 0..<daysSpan {
            let day = cal.date(byAdding: .day, value: d, to: cal.startOfDay(for: startDate)) ?? startDate
            var chosenIDs = Set<UUID>()
            var times: [Date] = []

            for idx in 0..<itemsPerDay {
                let hrRange: ClosedRange<Int>
                switch idx {
                case 0: hrRange = startHourRange
                case 1: hrRange = middayHourRange
                default: hrRange = afternoonHourRange
                }
                let hour = Int.random(in: hrRange)
                let minute = minuteOptions.randomElement() ?? 0
                let time = cal.date(bySettingHour: hour, minute: minute, second: 0, of: day) ?? day
                times.append(time)
            }

            if !allowSameDayClashes {
                times.sort()
                for i in 1..<times.count {
                    if times[i] <= times[i-1],
                       let bumped = cal.date(byAdding: .minute, value: 10, to: times[i-1]) {
                        times[i] = bumped
                    }
                }
            }

            for i in 0..<itemsPerDay {
                var id = attractionIDs.randomElement()!
                var spin = 0
                while chosenIDs.contains(id) && spin < 10 {
                    id = attractionIDs.randomElement()!
                    spin += 1
                }
                chosenIDs.insert(id)

                let memo: String? = (Double.random(in: 0...1) < memoChance) ? ["Quick bite", "Photo stop", "Must-see", "Short break"].randomElement()! : nil
                let newItem = TripItem(tripID: self.id, attractionID: id, day: day, time: times[i], memo: memo)
                self.items.append(newItem)
            }
        }
    }
}

// Convenience bulk insert
private extension ModelContext {
    func insertAll<T>(_ items: [T]) where T: PersistentModel {
        for i in items { insert(i) }
    }
}

// Lightweight attraction preview with deep-link button
struct AttractionDetailView: View {
    let attraction: Attraction

    var body: some View {
        VStack(spacing: 16) {
            VStack(spacing: 8) {
                Text(attraction.name.text(for: .en))
                    .font(.title2.weight(.bold))
                    .multilineTextAlignment(.center)
                Text(attraction.summary.text(for: .en))
                    .foregroundStyle(.secondary)
                    .multilineTextAlignment(.center)
            }

            NavigationLink {
                AttractionDetailPage(attraction: attraction)
            } label: {
                Label("View More Detail", systemImage: "arrow.right.circle.fill")
                    .font(.headline.weight(.semibold))
                    .frame(maxWidth: .infinity)
            }
            .buttonStyle(.borderedProminent)
            .tint(.accentColor)
            .padding(.top, 4)

            Spacer(minLength: 0)
        }
        .padding()
        .navigationTitle("Attraction")
        .navigationBarTitleDisplayMode(.inline)
    }
}
