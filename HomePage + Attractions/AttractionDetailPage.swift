//
//  AttractionDetailPage.swift
//  HKventure
//
//  Created by Lee Long Kwan on 16/11/2025.
//

import SwiftUI
import SwiftData
import MapKit

struct AttractionDetailPage: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context

    let attraction: Attraction

    // MARK: - Derived

    private var localizedName: String {
        attraction.name.text(for: app.language)
    }

    private var localizedSummary: String {
        attraction.summary.text(for: app.language)
    }

    private var categoryTitle: String {
        switch attraction.category {
        case .landmark: return localized("category.landmark")
        case .food:     return localized("category.food")
        case .culture:  return localized("category.culture")
        case .shopping: return localized("category.shopping")
        }
    }

    private var ratingText: String {
        String(format: "%.1f", attraction.rating)
    }

    // MARK: - Map helpers

    private var coordinate: CLLocationCoordinate2D? {
        let lat = attraction.latitude
        let lng = attraction.longitude
        guard (-90...90).contains(lat),
              (-180...180).contains(lng),
              !(lat == 0 && lng == 0) else {
            return nil
        }
        return CLLocationCoordinate2D(latitude: lat, longitude: lng)
    }

    private var initialMapRegion: MKCoordinateRegion {
        if let coord = coordinate {
            return MKCoordinateRegion(
                center: coord,
                span: MKCoordinateSpan(latitudeDelta: 0.01, longitudeDelta: 0.01)
            )
        } else {
            return MKCoordinateRegion(
                center: CLLocationCoordinate2D(latitude: 22.2819, longitude: 114.1588),
                span: MKCoordinateSpan(latitudeDelta: 0.1, longitudeDelta: 0.1)
            )
        }
    }

    // MARK: - Related queries

    private var comments: [Comment] {
        let attractionID = attraction.id
        let desc = FetchDescriptor<Comment>(
            predicate: #Predicate<Comment> { $0.attractionID == attractionID },
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return (try? context.fetch(desc)) ?? []
    }

    private var trips: [Trip] {
        let desc = FetchDescriptor<Trip>(
            sortBy: [SortDescriptor(\.createdAt, order: .reverse)]
        )
        return (try? context.fetch(desc)) ?? []
    }

    // MARK: - Dummy reviews

    private struct DummyReview: Identifiable {
        let id = UUID()
        let author: String
        let text: String
        let createdAt: Date
        let rating: Int
    }

    private var dummyReviews: [DummyReview] {
        [
            DummyReview(author: "Alice", text: "Amazing spot! The views were incredible and not too crowded in the morning.", createdAt: Date().addingTimeInterval(-86400 * 3), rating: 5),
            DummyReview(author: "Ben", text: "Worth the trip. Bring water and wear comfy shoes.", createdAt: Date().addingTimeInterval(-86400 * 7), rating: 4),
            DummyReview(author: "Chloe", text: "Great for photos at sunset. Easy access via MTR.", createdAt: Date().addingTimeInterval(-86400 * 12), rating: 5)
        ]
    }

    // MARK: - State

    @State private var newComment: String = ""
    @State private var selectedRating: Int = 5
    @State private var showCreateTrip = false

    @State private var showTimePicker = false
    @State private var selectedTrip: Trip? = nil

    // New: date separate from time-of-day
    @State private var selectedDate: Date = Date()

    @State private var startTime: Date = Date()
    @State private var endTime: Date = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()

    @State private var alsoAddToPlanner: Bool = false
    @State private var plannerStart: Date = Date()
    @State private var plannerEnd: Date = Calendar.current.date(byAdding: .hour, value: 1, to: Date()) ?? Date()

    // Map state
    @State private var region: MKCoordinateRegion = MKCoordinateRegion()
    @State private var annotations: [AnnotationItem] = []

    struct AnnotationItem: Identifiable {
        let id = UUID()
        let coordinate: CLLocationCoordinate2D
        let title: String
    }

    // Opening hours derived view model
    private var hours: OpeningHours? {
        inferredOpeningHours(for: attraction)
    }

    private var openNowBadge: (text: String, color: Color)? {
        guard let hours else { return nil }
        let now = Date()
        return hours.isOpen(at: now)
            ? (localized("open.now"), Color.green.opacity(0.85))
            : (localized("closed.now"), Color.red.opacity(0.85))
    }

    // MARK: - New: UI-local reviews for instant feedback

    @State private var userReviews: [UserReview] = []

    private struct UserReview: Identifiable {
        let id = UUID()
        let author: String
        let text: String
        let createdAt: Date
        let rating: Int
    }

    var body: some View {
        ZStack {
            Color.white.ignoresSafeArea()

            ScrollView {
                VStack(alignment: .leading, spacing: 16) {
                    // Header: Photo gallery from JSON photos
                    Group {
                        if !attraction.photos.isEmpty {
                            PhotoGallery(photos: attraction.photos)
                                .frame(height: 190)
                        } else {
                            Rectangle()
                                .fill(.gray.opacity(0.25))
                                .frame(height: 220)
                                .clipShape(RoundedRectangle(cornerRadius: DS.corner))
                        }
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text(localizedName)
                            .font(.title2)
                            .fontWeight(.bold)

                        HStack(spacing: 10) {
                            Label(categoryTitle, systemImage: "tag")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)

                            HStack(spacing: 6) {
                                Image(systemName: "star.fill")
                                    .foregroundStyle(.yellow)
                                Text(ratingText)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if let badge = openNowBadge {
                                Text(badge.text)
                                    .font(.caption2)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 4)
                                    .background(badge.color, in: Capsule())
                                    .foregroundStyle(.white)
                                    .accessibilityLabel(badge.text)
                            }
                        }
                    }

                    Text(localizedSummary)
                        .foregroundStyle(.secondary)

                    // Opening Hours
                    if let hours {
                        Group {
                            HKSectionHeader(title: localized("opening.hours"))
                            OpeningHoursView(language: app.language, hours: hours)
                        }
                    }

                    if !attraction.transport.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                        Group {
                            HKSectionHeader(title: localized("transport"))
                            Text(attraction.transport)
                                .foregroundStyle(.primary)
                        }
                    }

                    // Location map
                    Group {
                        HKSectionHeader(title: localized("location"))

                        if let _ = coordinate {
                            LocationMap(
                                language: app.language,
                                region: $region,
                                annotations: annotations,
                                openInMaps: openInAppleMaps
                            )
                        } else {
                            ContentUnavailableView(
                                localized("location.unavailable"),
                                systemImage: "mappin.slash",
                                description: Text(localized("location.unavailable.desc"))
                            )
                            .frame(maxWidth: .infinity)
                        }
                    }

                    // Reviews
                    Group {
                        HKSectionHeader(title: localized("reviews"))

                        // 1) Dummy reviews
                        if !dummyReviews.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(dummyReviews) { r in
                                    ReviewBubble(author: r.author, text: r.text, date: r.createdAt, rating: r.rating)
                                }
                            }
                        }

                        // 2) Newly posted (UI-local) reviews for instant feedback
                        if !userReviews.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(userReviews) { r in
                                    ReviewBubble(author: r.author, text: r.text, date: r.createdAt, rating: r.rating)
                                }
                            }
                        }

                        // 3) Persisted comments
                        if !comments.isEmpty {
                            VStack(spacing: 8) {
                                ForEach(comments, id: \.id) { c in
                                    ReviewBubble(
                                        author: c.author,
                                        text: c.text,
                                        date: c.createdAt,
                                        rating: c.rating ?? c.safeRating
                                    )
                                }
                            }
                        }

                        // Empty state if absolutely nothing
                        if dummyReviews.isEmpty && userReviews.isEmpty && comments.isEmpty {
                            ContentUnavailableView(
                                localized("reviews.empty"),
                                systemImage: "text.bubble",
                                description: Text(localized("reviews.empty.desc"))
                            )
                            .frame(maxWidth: .infinity)
                        }

                        // Composer
                        VStack(spacing: 8) {
                            StarSelector(max: 5, selection: $selectedRating)
                            HStack(spacing: 8) {
                                HKTextField(
                                    placeholder: localized("comment.placeholder"),
                                    text: $newComment
                                )

                                Button {
                                    submitComment()
                                } label: {
                                    Image(systemName: "paperplane.fill")
                                        .foregroundStyle(DS.accent)
                                }
                                .disabled(newComment
                                    .trimmingCharacters(in: .whitespacesAndNewlines)
                                    .isEmpty)
                                .buttonStyle(.plain)
                            }
                        }
                    }
                }
                .padding()
            }
            .scrollContentBackground(.hidden)
        }
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                // Add directly to planner (no trip required)
                Button {
                    let base = Date()
                    selectedDate = Calendar.current.startOfDay(for: base)
                    startTime = combine(date: selectedDate, time: base)
                    endTime = Calendar.current.date(byAdding: .hour, value: 1, to: startTime) ?? startTime
                    plannerStart = startTime
                    plannerEnd = endTime
                    selectedTrip = nil
                    alsoAddToPlanner = true
                    showTimePicker = true
                } label: {
                    Text(localized("add.to.planner"))
                }

                // Optional: add to an existing trip
                Menu {
                    if trips.isEmpty {
                        Button(localized("create.trip")) {
                            showCreateTrip = true
                        }
                    } else {
                        ForEach(trips, id: \.id) { t in
                            Button {
                                selectedTrip = t

                                let now = Date()
                                let baseDate = max(Calendar.current.startOfDay(for: now), Calendar.current.startOfDay(for: t.startDate))
                                selectedDate = baseDate

                                let baseTime = now
                                startTime = combine(date: selectedDate, time: baseTime)
                                endTime = Calendar.current.date(byAdding: .hour, value: 1, to: startTime) ?? startTime

                                plannerStart = startTime
                                plannerEnd = endTime
                                alsoAddToPlanner = false
                                showTimePicker = true
                            } label: {
                                Text(t.title)
                            }
                        }
                    }
                } label: {
                    Text(localized("add.to.trip"))
                }
            }
        }
        .sheet(isPresented: $showCreateTrip) {
            CreateTripForm()
        }
        .sheet(isPresented: $showTimePicker) {
            NavigationStack {
                Form {
                    Section(header: Text(localized("schedule.header"))) {
                        DatePicker(
                            localized("schedule.date"),
                            selection: $selectedDate,
                            displayedComponents: [.date]
                        )
                        .onChange(of: selectedDate) { _, newValue in
                            let prevStart = startTime
                            let prevEnd = endTime
                            startTime = combine(date: newValue, time: prevStart)
                            endTime = combine(date: newValue, time: prevEnd)
                            if endTime < startTime {
                                endTime = Calendar.current.date(byAdding: .hour, value: 1, to: startTime) ?? startTime
                            }
                            if alsoAddToPlanner {
                                plannerStart = startTime
                                plannerEnd = endTime
                            }
                        }

                        DatePicker(
                            localized("schedule.start"),
                            selection: $startTime,
                            displayedComponents: [.hourAndMinute]
                        )
                        .onChange(of: startTime) { _, newStart in
                            startTime = combine(date: selectedDate, time: newStart)
                            if endTime < startTime {
                                endTime = Calendar.current.date(byAdding: .minute, value: 30, to: startTime) ?? startTime
                            }
                        }

                        DatePicker(
                            localized("schedule.end"),
                            selection: $endTime,
                            displayedComponents: [.hourAndMinute]
                        )
                        .onChange(of: endTime) { _, newEnd in
                            endTime = combine(date: selectedDate, time: newEnd)
                            if endTime < startTime {
                                endTime = Calendar.current.date(byAdding: .minute, value: 30, to: startTime) ?? startTime
                            }
                        }
                    }

                    Section {
                        Toggle(localized("planner.toggle"), isOn: $alsoAddToPlanner)
                        if alsoAddToPlanner {
                            DatePicker(
                                localized("planner.start"),
                                selection: $plannerStart,
                                displayedComponents: [.hourAndMinute]
                            )
                            .onChange(of: plannerStart) { _, newVal in
                                plannerStart = combine(date: selectedDate, time: newVal)
                                if plannerEnd < plannerStart {
                                    plannerEnd = Calendar.current.date(byAdding: .minute, value: 30, to: plannerStart) ?? plannerStart
                                }
                            }

                            DatePicker(
                                localized("planner.end"),
                                selection: $plannerEnd,
                                displayedComponents: [.hourAndMinute]
                            )
                            .onChange(of: plannerEnd) { _, newVal in
                                plannerEnd = combine(date: selectedDate, time: newVal)
                                if plannerEnd < plannerStart {
                                    plannerEnd = Calendar.current.date(byAdding: .minute, value: 30, to: plannerStart) ?? plannerStart
                                }
                            }

                            Button(localized("planner.use.trip.times")) {
                                plannerStart = startTime
                                plannerEnd = endTime
                            }
                            .foregroundStyle(DS.accent)
                        }
                    }
                }
                .navigationTitle(localized("timepicker.title"))
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localized("common.cancel")) {
                            showTimePicker = false
                        }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(localized("common.confirm")) {
                            if let t = selectedTrip {
                                addToTrip(t, start: startTime, end: endTime)
                            }
                            if alsoAddToPlanner {
                                addToPlanner(attraction, start: plannerStart, end: plannerEnd)
                            }
                            showTimePicker = false
                        }
                        .disabled(endTime < startTime || (alsoAddToPlanner && plannerEnd < plannerStart))
                    }
                }
            }
        }
        .navigationBarTitleDisplayMode(.inline)
        .preferredColorScheme(.light)
        .onAppear {
            region = initialMapRegion
            if let coord = coordinate {
                annotations = [AnnotationItem(coordinate: coord, title: localizedName)]
            } else {
                annotations = []
            }
            // Optional: keep local mirror empty so only new posts show immediately.
            // If you prefer to preload, uncomment this:
            // userReviews = comments.map { UserReview(author: $0.author, text: $0.text, createdAt: $0.createdAt, rating: $0.rating ?? 5) }
        }
    }

    // MARK: - Actions

    private func submitComment() {
        let text = newComment.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }

        let now = Date()
        let author = currentUserDisplayName()

        // 1) Immediate UI feedback
        let uiReview = UserReview(
            author: author,
            text: text,
            createdAt: now,
            rating: selectedRating
        )
        userReviews.insert(uiReview, at: 0)

        // 2) Persist comment
        let c = Comment(
            attractionID: attraction.id,
            author: author,
            text: text
        )
        // If your Comment model has rating: Int? property, set it here:
        // c.rating = selectedRating
        c.createdAt = now

        context.insert(c)
        do {
            try context.save()
            newComment = ""
            selectedRating = 5
        } catch {
            print("Failed to save comment: (error)")
            if let idx = userReviews.firstIndex(where: { $0.id == uiReview.id }) {
                userReviews.remove(at: idx)
            }
        }
    }

    private func currentUserDisplayName() -> String {
        if let name = UserDefaults.standard.string(forKey: "displayName")?
            .trimmingCharacters(in: .whitespacesAndNewlines),
           !name.isEmpty {
            return name
        }
        return Strings.localized["You"]?[app.language] ?? "You"
    }

    private func addToTrip(_ trip: Trip) {
        let base = max(trip.startDate, Date())
        let defaultEnd = Calendar.current.date(byAdding: .hour, value: 1, to: base) ?? base
        addToTrip(trip, start: base, end: defaultEnd)
    }

    private func addToTrip(_ trip: Trip, start: Date, end: Date) {
        let day = Calendar.current.startOfDay(for: start)
        let item = TripItem(
            tripID: trip.id,
            attractionID: attraction.id,
            day: day,
            time: start
        )
        trip.items.append(item)
        context.insert(item)
        do { try context.save() } catch { print("Failed to add to trip: ", error) }
    }

    private func addToPlanner(_ attraction: Attraction, start: Date, end: Date) {
        let locationText: String? = {
            let district = attraction.district.trimmingCharacters(in: .whitespacesAndNewlines)
            if !district.isEmpty { return district }
            let lat = attraction.latitude
            let lng = attraction.longitude
            let ok = (-90...90).contains(lat) && (-180...180).contains(lng) && !(lat == 0 && lng == 0)
            return ok ? String(format: "%.5f, %.5f", lat, lng) : nil
        }()

        let day = Calendar.current.startOfDay(for: start)
        let title = attraction.name.text(for: app.language)

        let plannerItem = PlannerItem(
            attractionID: attraction.id,
            title: title,
            day: day,
            startTime: start,
            endTime: end,
            location: locationText
        )

        context.insert(plannerItem)
        do { try context.save() } catch { print("Failed to add to planner: ", error) }
    }

    private func openInAppleMaps() {
        guard let coord = coordinate else { return }
        let placemark = MKPlacemark(coordinate: coord)
        let item = MKMapItem(placemark: placemark)
        item.name = localizedName
        let launchOptions = [MKLaunchOptionsDirectionsModeKey: MKLaunchOptionsDirectionsModeWalking]
        item.openInMaps(launchOptions: launchOptions)
    }

    // MARK: - Helpers for combining date + time and clamping

    private func combine(date: Date, time: Date) -> Date {
        let cal = Calendar.current
        let d = cal.dateComponents([.year, .month, .day], from: date)
        let t = cal.dateComponents([.hour, .minute, .second], from: time)
        var combined = DateComponents()
        combined.year = d.year
        combined.month = d.month
        combined.day = d.day
        combined.hour = t.hour
        combined.minute = t.minute
        combined.second = t.second
        return cal.date(from: combined) ?? date
    }

    private func clamp(_ value: Date, to range: ClosedRange<Date>) -> Date {
        return min(max(value, range.lowerBound), range.upperBound)
    }
}

// MARK: - Review bubble

private struct ReviewBubble: View {
    let author: String
    let text: String
    let date: Date
    let rating: Int

    private var dateText: String {
        let f = DateFormatter()
        f.dateStyle = .medium
        f.timeStyle = .short
        return f.string(from: date)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(alignment: .firstTextBaseline) {
                Text(author)
                    .font(.subheadline)
                    .fontWeight(.semibold)
                Spacer()
                Text(dateText)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 2) {
                ForEach(1...5, id: \.self) { i in
                    Image(systemName: i <= rating ? "star.fill" : "star")
                        .foregroundStyle(i <= rating ? .yellow : .gray.opacity(0.5))
                        .imageScale(.small)
                }
            }

            Text(text)
                .font(.subheadline)
                .foregroundStyle(.primary)
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        .overlay(
            RoundedRectangle(cornerRadius: DS.corner)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.03), radius: 2, x: 0, y: 1)
    }
}

// MARK: - Star selector

private struct StarSelector: View {
    let max: Int
    @Binding var selection: Int

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...max, id: \.self) { value in
                Button {
                    selection = value
                } label: {
                    Image(systemName: value <= selection ? "star.fill" : "star")
                        .foregroundStyle(value <= selection ? .yellow : .gray.opacity(0.5))
                        .imageScale(.large)
                        .contentTransition(.symbolEffect(.replace))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(value) \(value == 1 ? "star" : "stars")")
            }
            Spacer()
            Text("\(selection)/\(max)")
                .font(.caption)
                .foregroundStyle(.secondary)
        }
        .padding(10)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        .overlay(
            RoundedRectangle(cornerRadius: DS.corner)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
    }
}

// MARK: - Map pin

private struct PinView: View {
    var title: String
    var body: some View {
        ZStack {
            Circle()
                .fill(DS.accent)
                .frame(width: 12, height: 12)
            Circle()
                .strokeBorder(.white, lineWidth: 2)
                .frame(width: 12, height: 12)
        }
        .accessibilityLabel(title)
    }
}

// MARK: - Comment rating helper

private extension Comment {
    var safeRating: Int {
        return 5
    }
}

// MARK: - Compact Map Subview

private struct LocationMap: View {
    let language: Language
    @Binding var region: MKCoordinateRegion
    let annotations: [AttractionDetailPage.AnnotationItem]
    let openInMaps: () -> Void

    var body: some View {
        Map(
            coordinateRegion: $region,
            annotationItems: annotations
        ) { item in
            MapAnnotation(coordinate: item.coordinate) {
                PinView(title: item.title)
            }
        }
        .frame(height: 220)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        .overlay(alignment: .topTrailing) {
            Button(action: openInMaps) {
                Label(
                    localized("open.in.maps"),
                    systemImage: "map"
                )
                .font(.caption)
                .padding(.horizontal, 10)
                .padding(.vertical, 6)
                .background(.ultraThinMaterial, in: Capsule())
            }
            .padding(8)
        }
    }

    private func localized(_ key: String) -> String {
        Strings.localized[key]?[language] ?? (key == "open.in.maps" ? "Open in Maps" : key)
    }
}

// MARK: - Photo gallery

private struct PhotoGallery: View {
    let photos: [String]

    var body: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                ForEach(photos, id: \.self) { fname in
                    BundleImage(filename: fname, contentMode: .fill)
                        .frame(width: 280, height: 180)
                        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
                        .overlay(
                            RoundedRectangle(cornerRadius: DS.corner)
                                .stroke(Color.black.opacity(0.06), lineWidth: 1)
                        )
                        .accessibilityHidden(true)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
        }
    }
}

// MARK: - Opening Hours models and view

struct OpeningHours: Hashable {
    struct Range: Hashable {
        let start: DateComponents
        let end: DateComponents
    }
    var weekly: [Int: [Range]]
    var notes: String?

    func isOpen(at date: Date, calendar: Calendar = .current) -> Bool {
        let wd = calendar.component(.weekday, from: date)
        let comps = calendar.dateComponents([.hour, .minute], from: date)
        guard let todayRanges = weekly[wd] else { return false }
        for r in todayRanges {
            if let sMin = r.start.totalMinutes, let eMin = r.end.totalMinutes, let cMin = comps.totalMinutes {
                if sMin <= cMin && cMin < eMin { return true }
            }
        }
        return false
    }
}

private extension DateComponents {
    var totalMinutes: Int? {
        guard let h = hour, let m = minute else { return nil }
        return h * 60 + m
    }
}

private struct OpeningHoursView: View {
    let language: Language
    let hours: OpeningHours

    private var calendar: Calendar {
        var cal = Calendar.current
        cal.locale = Locale(identifier: localeID(for: language))
        return cal
    }

    private var today: Int {
        calendar.component(.weekday, from: Date())
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(1...7, id: \.self) { wd in
                HStack(alignment: .firstTextBaseline) {
                    Text(shortWeekdayName(for: wd))
                        .font(.subheadline)
                        .frame(width: 46, alignment: .leading)
                        .foregroundStyle(wd == today ? DS.accent : .secondary)

                    if let ranges = hours.weekly[wd], !ranges.isEmpty {
                        Text(ranges.map { format(range: $0) }.joined(separator: ", "))
                            .font(.subheadline)
                            .foregroundStyle(.primary)
                    } else {
                        Text(localized("closed"))
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    Spacer()

                    if wd == today {
                        let openNow = hours.isOpen(at: Date(), calendar: calendar)
                        Text(openNow ? localized("open.now") : localized("closed.now"))
                            .font(.caption2)
                            .padding(.horizontal, 8)
                            .padding(.vertical, 4)
                            .background((openNow ? Color.green : Color.red).opacity(0.85), in: Capsule())
                            .foregroundStyle(.white)
                            .accessibilityHidden(true)
                    }
                }
                .padding(.vertical, 4)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(wd == today ? Color.black.opacity(0.03) : .clear)
                )
            }

            if let notes = hours.notes, !notes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                Divider().padding(.vertical, 4)
                HStack(alignment: .top, spacing: 8) {
                    Image(systemName: "info.circle")
                        .foregroundStyle(DS.accent)
                    Text(notes)
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        .overlay(
            RoundedRectangle(cornerRadius: DS.corner)
                .stroke(Color.black.opacity(0.06), lineWidth: 1)
        )
        .accessibilityElement(children: .combine)
    }

    private func shortWeekdayName(for weekday: Int) -> String {
        switch language {
        case .zh:
            return ["", "日", "一", "二", "三", "四", "五", "六"][weekday]
        default:
            return ["", "Sun", "Mon", "Tue", "Wed", "Thu", "Fri", "Sat"][weekday]
        }
    }

    private func format(range: OpeningHours.Range) -> String {
        let f = DateFormatter()
        f.locale = Locale(identifier: localeID(for: language))
        f.timeStyle = .short
        let cal = calendar

        func date(from comps: DateComponents) -> Date? {
            var base = DateComponents()
            base.year = 2025; base.month = 1; base.day = 1
            base.hour = comps.hour; base.minute = comps.minute
            return cal.date(from: base)
        }

        let start = date(from: range.start)
        let end = date(from: range.end)
        let s = start.map { f.string(from: $0) } ?? "--"
        let e = end.map { f.string(from: $0) } ?? "--"
        return "\(s)–\(e)"
    }

    private func localized(_ key: String) -> String {
        Strings.localized[key]?[language] ?? {
            switch key {
            case "closed": return language == .zh ? "休息" : "Closed"
            case "open.now": return language == .zh ? "現正營業" : "Open now"
            case "closed.now": return language == .zh ? "現在休息" : "Closed now"
            default: return key
            }
        }()
    }
}

private func localeID(for language: Language) -> String {
    switch language {
    case .zh: return "zh-Hant-HK"
    case .es: return "es-ES"
    case .fr: return "fr-FR"
    case .de: return "de-DE"
    default: return "en-HK"
    }
}

// MARK: - Localization helpers (reuse Strings.swift map)

private extension AttractionDetailPage {
    func localized(_ key: String) -> String {
        Strings.localized[key]?[app.language] ?? fallbackForKey(key)
    }

    func fallbackForKey(_ key: String) -> String {
        switch key {
        case "transport": return "Transport"
        case "location": return "Location"
        case "reviews": return "Reviews"
        case "opening.hours": return "Opening hours"
        case "open.now": return "Open now"
        case "closed.now": return "Closed now"
        case "closed": return "Closed"
        case "category.landmark": return "Landmark"
        case "category.food": return "Food"
        case "category.culture": return "Culture"
        case "category.shopping": return "Shopping"
        case "create.trip": return "Create Trip"
        case "add.to.trip": return "Add to Trip"
        case "add.to.planner": return "Add to Planner"
        case "open.in.maps": return "Open in Maps"
        case "schedule.header": return "Schedule"
        case "schedule.date": return "Date"
        case "schedule.start": return "Start time"
        case "schedule.end": return "End time"
        case "timepicker.title": return "Pick the time"
        case "planner.toggle": return "Add to planner"
        case "planner.start": return "Start time"
        case "planner.end": return "End time"
        case "planner.use.trip.times": return "Use trip times"
        case "common.cancel": return "Cancel"
        case "common.confirm": return "Confirm"
        case "reviews.empty": return "No user reviews yet"
        case "reviews.empty.desc": return "Be the first to leave a comment."
        case "comment.placeholder": return "Add a comment…"
        case "location.unavailable": return "Location unavailable"
        case "location.unavailable.desc": return "This attraction has no coordinates."
        default:
            return key
        }
    }
}

// MARK: - Inference for demo data (remove once you have real hours on your model)

private func inferredOpeningHours(for attraction: Attraction) -> OpeningHours? {
    let lowerName = attraction.name.text(for: .en).lowercased()

    func range(_ h1: Int, _ m1: Int, _ h2: Int, _ m2: Int) -> OpeningHours.Range {
        OpeningHours.Range(start: DateComponents(hour: h1, minute: m1),
                           end: DateComponents(hour: h2, minute: m2))
    }

    let weekdays = [2,3,4,5,6] // Mon-Fri
    let saturday = 7
    let sunday = 1

    if lowerName.contains("night market") || lowerName.contains("temple street") {
        var w: [Int: [OpeningHours.Range]] = [:]
        for d in 1...7 { w[d] = [range(16, 0, 23, 0)] }
        return OpeningHours(weekly: w, notes: localizedStatic("hours.note.typical"))
    }

    if attraction.category == .food || lowerName.contains("dim sum") || lowerName.contains("tea house") || lowerName.contains("lan kwai fong") {
        var w: [Int: [OpeningHours.Range]] = [:]
        for d in weekdays { w[d] = [range(11, 0, 22, 0)] }
        w[saturday] = [range(10, 0, 23, 0)]
        w[sunday] = [range(10, 0, 22, 0)]
        return OpeningHours(weekly: w, notes: localizedStatic("hours.note.kitchen.last"))
    }

    if attraction.category == .culture || lowerName.contains("museum") || lowerName.contains("temple") || lowerName.contains("monastery") {
        var w: [Int: [OpeningHours.Range]] = [:]
        if lowerName.contains("museum") {
            for d in [1,3,4,5,6,7] { w[d] = [range(10, 0, 18, 0)] }
            w[2] = []
            w[3] = []
            return OpeningHours(weekly: w, notes: localizedStatic("hours.note.check.holiday"))
        } else {
            var w2: [Int: [OpeningHours.Range]] = [:]
            for d in 1...7 { w2[d] = [range(8, 0, 17, 0)] }
            return OpeningHours(weekly: w2, notes: nil)
        }
    }

    if attraction.category == .landmark || lowerName.contains("park") || lowerName.contains("promenade") || lowerName.contains("hike") {
        var w: [Int: [OpeningHours.Range]] = [:]
        for d in 1...7 { w[d] = [range(0, 0, 24, 0)] }
        return OpeningHours(weekly: w, notes: nil)
    }

    if attraction.category == .shopping {
        var w: [Int: [OpeningHours.Range]] = [:]
        for d in weekdays { w[d] = [range(11, 0, 21, 0)] }
        w[saturday] = [range(10, 0, 22, 0)]
        w[sunday] = [range(10, 0, 21, 0)]
        return OpeningHours(weekly: w, notes: nil)
    }

    return nil
}

private func localizedStatic(_ key: String) -> String {
    switch key {
    case "hours.note.typical":
        return "Typical hours shown; individual vendors may vary."
    case "hours.note.kitchen.last":
        return "Kitchen last orders ~30–60 min before closing."
    case "hours.note.check.holiday":
        return "Hours may change on public holidays—check ahead."
    default:
        return ""
    }
}
