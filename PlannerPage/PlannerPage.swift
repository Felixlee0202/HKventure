//
//  PlannerPage.swift
//  HKventure
//
//  Created by Lee Long Kwan on 16/11/2025.
//

import SwiftUI
import SwiftData
import Foundation

// MARK: - PlannerPage

struct PlannerPage: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context

    @State private var showCreate = false

    // Calendar state
    @State private var selectedTrip: Trip?
    @State private var selectedDay: Date? = nil
    @State private var currentMonth: Date = Date()

    @Query(sort: [SortDescriptor(\Trip.createdAt, order: .reverse)])
    private var trips: [Trip]

    @Query(sort: [
        SortDescriptor(\PlannerItem.day, order: .forward),
        SortDescriptor(\PlannerItem.startTime, order: .forward)
    ])
    private var plannerItemsAll: [PlannerItem]

    @State private var plannerEnabled: Bool = UserDefaults.standard.bool(forKey: "plannerEnabled")

    // Items filtered to the selected trip
    private var itemsForSelectedTrip: [TripItem] {
        guard let trip = selectedTrip else { return [] }
        return trip.items.sorted { $0.time < $1.time }
    }

    // Items filtered by selected day if set
    private var itemsForSelectedDay: [TripItem] {
        guard let day = selectedDay else { return itemsForSelectedTrip }
        let cal = Calendar.current
        return itemsForSelectedTrip.filter { cal.isDate($0.day, inSameDayAs: day) }
    }

    // Planner items for selected day (only shown when plannerEnabled is true)
    private var plannerItemsForSelectedDay: [PlannerItem] {
        guard plannerEnabled, let day = selectedDay else { return [] }
        let cal = Calendar.current
        return plannerItemsAll.filter { cal.isDate($0.day, inSameDayAs: day) }
    }

    var body: some View {
        NavigationStack {
            ZStack {
                Color.white.ignoresSafeArea()
                content
            }
            .navigationTitle(LocalizationService.t("planner.title", app.language))
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        showCreate = true
                    } label: {
                        Label(LocalizationService.t("create.trip", app.language), systemImage: "plus")
                    }
                }
            }
        }
        .sheet(isPresented: $showCreate) {
            CreateTripForm()
        }
        .onAppear {
            initSelection()
            // One-shot selection from Community copy
            if let copied = UserDefaults.standard.string(forKey: "copiedTripID"),
               let uuid = UUID(uuidString: copied),
               let match = trips.first(where: { $0.id == uuid }) {
                selectedTrip = match
                let cal = Calendar.current
                selectedDay = cal.startOfDay(for: max(match.startDate, Date()))
                currentMonth = selectedDay ?? Date()
                UserDefaults.standard.removeObject(forKey: "copiedTripID")
            }
        }
        .onChange(of: trips) { _, newTrips in
            handleTripsChange(newTrips)
        }
        .preferredColorScheme(.light)
    }

    private func setPlannerEnabled(_ value: Bool) {
        plannerEnabled = value
        UserDefaults.standard.set(value, forKey: "plannerEnabled")
    }

    // MARK: - Content

    @ViewBuilder
    private var content: some View {
        if trips.isEmpty {
            ContentUnavailableView(
                LocalizationService.t("No trips yet", app.language),
                systemImage: "calendar.badge.exclamationmark",
                description: Text(LocalizationService.t("Create your first trip to start planning.", app.language))
            )
        } else {
            VStack(spacing: 12) {
                calendarCard
                agendaList
            }
            .padding(.horizontal)
            .padding(.bottom)
        }
    }

    // MARK: - Subviews

    private var calendarCard: some View {
        Group {
            if let trip = selectedTrip {
                VStack(spacing: 8) {
                    HStack {
                        Spacer()
                        Text("\(trip.startDate.short()) – \(trip.endDate.short())")
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }

                    PlannerCalendarView(
                        trip: trip,
                        selectedDay: $selectedDay,
                        currentMonth: $currentMonth,
                        onDayChosen: { day in
                            reanchorTrip(to: day, for: trip)
                        }
                    )
                    .clipShape(RoundedRectangle(cornerRadius: DS.corner))
                    .background(
                        RoundedRectangle(cornerRadius: DS.corner)
                            .fill(Color.white)
                            .overlay(
                                RoundedRectangle(cornerRadius: DS.corner)
                                    .stroke(Color.black.opacity(0.06), lineWidth: 1)
                            )
                    )
                }
            }
        }
    }

    private var agendaList: some View {
        Group {
            if let trip = selectedTrip {
                VStack(alignment: .leading, spacing: 8) {
                    HStack {
                        Text(selectedDayTitle(for: selectedDay, fallback: trip))
                            .font(.headline)
                        Spacer()
                        NavigationLink(
                            LocalizationService.t("Edit", app.language),
                            destination: CreateTripForm(editing: trip)
                        )
                    }

                    if itemsForSelectedDay.isEmpty && plannerItemsForSelectedDay.isEmpty {
                        ContentUnavailableView(
                            LocalizationService.t("No plans yet", app.language),
                            systemImage: "calendar.badge.plus",
                            description: Text(LocalizationService.t("Add attractions from details to build your day.", app.language))
                        )
                        .frame(maxWidth: .infinity)
                    } else {
                        List {
                            // Trip items grouped by hour
                            ForEach(groupByHour(itemsForSelectedDay), id: \.key) { hour, items in
                                Section(header: Text(hourHeader(hour))) {
                                    ForEach(items, id: \.id) { item in
                                        TripItemRowEditable(item: item)
                                            .environmentObject(app)
                                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                Button(role: .destructive) {
                                                    deleteTripItem(item)
                                                } label: {
                                                    Label(LocalizationService.t("Delete", app.language), systemImage: "trash")
                                                }
                                            }
                                    }
                                }
                            }

                            // Planner-only items (only if plannerEnabled is true)
                            if !plannerItemsForSelectedDay.isEmpty {
                                Section(header: Text(LocalizationService.t("Planner", app.language))) {
                                    ForEach(plannerItemsForSelectedDay, id: \.id) { p in
                                        PlannerItemRowEditable(item: p, language: app.language)
                                            .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                                                Button(role: .destructive) {
                                                    deletePlannerItem(p)
                                                } label: {
                                                    Label(LocalizationService.t("Delete", app.language), systemImage: "trash")
                                                }
                                            }
                                    }
                                }
                            }
                        }
                        .listStyle(.insetGrouped)
                        .frame(maxHeight: 420)
                        .scrollContentBackground(.hidden)
                        .background(Color.white)
                    }
                }
            }
        }
    }

    // MARK: - Delete helpers

    private func deleteTripItem(_ item: TripItem) {
        if let t = selectedTrip {
            if let idx = t.items.firstIndex(where: { $0.id == item.id }) {
                t.items.remove(at: idx)
            }
        }
        context.delete(item)
        do { try context.save() } catch { print("Delete TripItem error:", error) }
    }

    private func deletePlannerItem(_ item: PlannerItem) {
        context.delete(item)
        do { try context.save() } catch { print("Delete PlannerItem error:", error) }
    }

    // MARK: - Selection lifecycle

    private func initSelection() {
        if selectedTrip == nil { selectedTrip = trips.first }
        if let t = selectedTrip, selectedDay == nil {
            selectedDay = Calendar.current.startOfDay(for: max(t.startDate, Date()))
        }
    }

    private func handleTripsChange(_ newTrips: [Trip]) {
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

    // MARK: - Trip re-anchor

    private func reanchorTrip(to newStartDay: Date, for trip: Trip) {
        let cal = Calendar.current

        let oldStart = cal.startOfDay(for: trip.startDate)
        let oldEnd = cal.startOfDay(for: trip.endDate)
        let newStart = cal.startOfDay(for: newStartDay)

        // Duration in days (inclusive)
        let spanDays = max(1, (cal.dateComponents([.day], from: oldStart, to: oldEnd).day ?? 0) + 1)
        let newEnd = cal.date(byAdding: .day, value: spanDays - 1, to: newStart) ?? newStart

        // Delta days from old start to new start
        let deltaDays = (cal.dateComponents([.day], from: oldStart, to: newStart).day) ?? 0

        // Update trip dates
        trip.startDate = newStart
        trip.endDate = newEnd

        // Shift each item preserving its time-of-day
        for item in trip.items {
            if let newItemDay = cal.date(byAdding: .day, value: deltaDays, to: cal.startOfDay(for: item.day)) {
                item.day = newItemDay
            }
            if let newItemTime = cal.date(byAdding: .day, value: deltaDays, to: item.time) {
                item.time = newItemTime
            }
        }

        do {
            try context.save()
        } catch {
            print("Failed to save reanchored trip:", error)
        }

        // Update UI selections
        selectedDay = newStart
        currentMonth = newStart
    }

    // MARK: - Helpers

    private func fetchAttraction(id: UUID) -> Attraction? {
        let desc = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        return (try? context.fetch(desc))?.first
    }

    private func selectedDayTitle(for day: Date?, fallback trip: Trip) -> String {
        if let d = day {
            return DateFormatter.localizedString(from: d, dateStyle: .full, timeStyle: .none)
        } else {
            return LocalizationService.t("planner.all.items", app.language)
        }
    }

    private func groupByHour(_ items: [TripItem]) -> [(key: Int, value: [TripItem])] {
        let cal = Calendar.current
        let dict = Dictionary(grouping: items) { item in
            cal.component(.hour, from: item.time)
        }
        return dict.keys.sorted().map { ($0, dict[$0]!.sorted { $0.time < $1.time }) }
    }

    private func hourHeader(_ hour: Int) -> String {
        var comps = DateComponents()
        comps.hour = hour
        let cal = Calendar.current
        let date = cal.date(from: comps) ?? Date()
        return DateFormatter.localizedString(from: date, dateStyle: .none, timeStyle: .short)
    }
}

// MARK: - Calendar View

private struct PlannerCalendarView: View {
    let trip: Trip
    @Binding var selectedDay: Date?
    @Binding var currentMonth: Date
    var onDayChosen: ((Date) -> Void)? = nil

    private var cal: Calendar { Calendar.current }

    private var monthDays: [Date] {
        let interval = cal.dateInterval(of: .month, for: currentMonth) ?? DateInterval()
        let start = interval.start
        let daysInMonth = cal.range(of: .day, in: .month, for: start)?.count ?? 30

        let firstWeekday = cal.component(.weekday, from: start)
        let leading = (firstWeekday + 6) % 7

        var days: [Date] = []
        if leading > 0 {
            for i in 0..<leading {
                if let d = cal.date(byAdding: .day, value: i - leading, to: start) {
                    days.append(d)
                }
            }
        }
        for i in 0..<daysInMonth {
            if let d = cal.date(byAdding: .day, value: i, to: start) {
                days.append(d)
            }
        }
        while days.count % 7 != 0 {
            if let last = days.last, let next = cal.date(byAdding: .day, value: 1, to: last) {
                days.append(next)
            } else { break }
        }
        return days
    }

    private var tripStart: Date { cal.startOfDay(for: trip.startDate) }
    private var tripEnd: Date { cal.startOfDay(for: trip.endDate) }

    private func isInTrip(_ day: Date) -> Bool {
        let d = cal.startOfDay(for: day)
        return d >= tripStart && d <= tripEnd
    }

    private func isSelected(_ day: Date) -> Bool {
        guard let sel = selectedDay else { return false }
        return cal.isDate(sel, inSameDayAs: day)
    }

    private func isInCurrentMonth(_ day: Date) -> Bool {
        cal.isDate(day, equalTo: currentMonth, toGranularity: .month)
    }

    var body: some View {
        VStack(spacing: 8) {
            header
            grid
        }
        .padding(12)
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
    }

    private var header: some View {
        HStack {
            Button {
                withAnimation(.easeInOut) {
                    currentMonth = cal.date(byAdding: .month, value: -1, to: currentMonth) ?? currentMonth
                }
            } label: {
                Image(systemName: "chevron.left")
            }
            Spacer()
            Text(monthTitle(for: currentMonth))
                .font(.headline)
            Spacer()
            Button {
                withAnimation(.easeInOut) {
                    currentMonth = cal.date(byAdding: .month, value: 1, to: currentMonth) ?? currentMonth
                }
            } label: {
                Image(systemName: "chevron.right")
            }
        }
        .foregroundStyle(.primary)
    }

    private var grid: some View {
        VStack(spacing: 6) {
            let symbols = weekdaySymbols()
            HStack {
                ForEach(symbols, id: \.self) { s in
                    Text(s)
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                }
            }

            let columns = Array(repeating: GridItem(.flexible(), spacing: 6), count: 7)
            LazyVGrid(columns: columns, spacing: 6) {
                ForEach(monthDays, id: \.self) { day in
                    dayCell(day)
                }
            }
        }
    }

    private func dayCell(_ day: Date) -> some View {
        let dayNumber = Calendar.current.component(.day, from: day)
        let inTrip = isInTrip(day)
        let selected = isSelected(day)
        let inCurrent = isInCurrentMonth(day)

        return Button {
            onDayChosen?(day)
            selectedDay = day
        } label: {
            ZStack {
                let baseFill = Color.white
                if selected {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(DS.accent.opacity(0.95))
                } else {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(baseFill)
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(
                                    inTrip ? DS.accent.opacity(0.25) : Color.black.opacity(0.08),
                                    lineWidth: 1
                                )
                        )
                }

                Text("\(dayNumber)")
                    .font(.subheadline)
                    .fontWeight(selected ? .bold : .regular)
                    .foregroundStyle(selected ? Color.white : (inCurrent ? .primary : .secondary))
                    .frame(height: 28)
            }
        }
        .buttonStyle(.plain)
        .overlay(alignment: .bottom) {
            if hasItems(on: day) {
                Circle()
                    .fill(selected ? Color.white.opacity(0.9) : DS.accent)
                    .frame(width: 4, height: 4)
                    .padding(.bottom, 2)
            }
        }
        .accessibilityLabel(accessibilityLabel(for: day, selected: selected, inTrip: inTrip))
    }

    private func hasItems(on day: Date) -> Bool {
        let cal = Calendar.current
        return trip.items.contains { cal.isDate($0.day, inSameDayAs: day) }
    }

    private func monthTitle(for date: Date) -> String {
        let f = DateFormatter()
        f.dateFormat = "LLLL yyyy"
        return f.string(from: date)
    }

    private func weekdaySymbols() -> [String] {
        var syms = DateFormatter().shortWeekdaySymbols ?? []
        if syms.count == 7 {
            let sundayFirst = syms
            let monIndex = sundayFirst.firstIndex(where: { $0.lowercased().hasPrefix("m") }) ?? 1
            syms = Array(sundayFirst[monIndex...] + sundayFirst[..<monIndex])
        }
        return syms
    }

    private func accessibilityLabel(for day: Date, selected: Bool, inTrip: Bool) -> String {
        let dayStr = DateFormatter.localizedString(from: day, dateStyle: .full, timeStyle: .none)
        var parts = [dayStr]
        if selected { parts.append(NSLocalizedString("Selected", comment: "")) }
        if inTrip { parts.append(NSLocalizedString("In trip range", comment: "")) }
        return parts.joined(separator: ", ")
    }
}

// MARK: - Editable TripItem row with navigation affordance

private struct TripItemRowEditable: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context

    let item: TripItem

    @State private var localTime: Date = Date()
    @State private var navigateToAttraction: Attraction? = nil

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 12) {
                Image(systemName: "mappin.and.ellipse")
                Button {
                    if let a = fetchAttraction(id: item.attractionID) {
                        navigateToAttraction = a
                    }
                } label: {
                    Text(attractionName(for: item.attractionID) ?? LocalizationService.t("Attraction", app.language))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)

                Spacer()

                Text(item.time.formatted(date: .omitted, time: .shortened))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
                    .frame(minWidth: 68, alignment: .trailing)
            }

            HStack(spacing: 12) {
                Label("", systemImage: "clock")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                DatePicker(
                    "",
                    selection: Binding(
                        get: { localTime },
                        set: { newVal in
                            localTime = newVal
                            applyTimeChange(newVal)
                        }
                    ),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
                .datePickerStyle(.compact)
                .tint(DS.accent)
                Spacer()
            }
        }
        .onAppear {
            localTime = item.time
        }
        .background(
            NavigationLink(
                destination: Group {
                    if let a = navigateToAttraction {
                        AttractionDetailPage(attraction: a)
                    } else {
                        EmptyView()
                    }
                },
                isActive: Binding(
                    get: { navigateToAttraction != nil },
                    set: { active in
                        if !active { navigateToAttraction = nil }
                    }
                ),
                label: { EmptyView() }
            )
            .hidden()
        )
    }

    private func applyTimeChange(_ newTime: Date) {
        let cal = Calendar.current
        let comps = cal.dateComponents([.hour, .minute, .second], from: newTime)
        let day = cal.startOfDay(for: item.day)
        if let updated = cal.date(bySettingHour: comps.hour ?? 0, minute: comps.minute ?? 0, second: comps.second ?? 0, of: day) {
            item.time = updated
            do { try context.save() } catch { print("Save TripItem time error:", error) }
        }
    }

    private func fetchAttraction(id: UUID) -> Attraction? {
        let desc = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        return (try? context.fetch(desc))?.first
    }

    private func attractionName(for id: UUID) -> String? {
        fetchAttraction(id: id)?.name.text(for: app.language)
    }
}

// MARK: - Editable PlannerItem row (no navigation)

private struct PlannerItemRowEditable: View {
    @Environment(\.modelContext) private var context
    let item: PlannerItem
    let language: Language

    @State private var localStart: Date = Date()
    @State private var localEnd: Date = Date()
    @State private var showEndEditor: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 10) {
                Image(systemName: "calendar")
                VStack(alignment: .leading, spacing: 2) {
                    Text(item.title.isEmpty ? (attractionName(for: item.attractionID) ?? LocalizationService.t("Planner item", language)) : item.title)
                        .lineLimit(1)
                    if let loc = item.location, !loc.isEmpty {
                        Text(loc).font(.caption).foregroundStyle(.secondary)
                    }
                }
                Spacer()
                Text(item.startTime.formatted(date: .omitted, time: .shortened))
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
            }

            HStack(spacing: 12) {
                Label("", systemImage: "clock")
                    .labelStyle(.iconOnly)
                    .foregroundStyle(.secondary)
                DatePicker(
                    "",
                    selection: Binding(get: { localStart }, set: { newVal in
                        localStart = newVal
                        item.startTime = snapToSameDayPreservingHM(baseDay: item.day, newTime: newVal)
                        if item.endTime < item.startTime {
                            item.endTime = item.startTime
                            localEnd = item.endTime
                        }
                        try? context.save()
                    }),
                    displayedComponents: .hourAndMinute
                )
                .labelsHidden()
                .datePickerStyle(.compact)

                Spacer()

                Toggle(isOn: $showEndEditor) {
                    Text(LocalizationService.t("End", language))
                }
                .toggleStyle(.button)
                .buttonStyle(.borderedProminent)
                .tint(DS.accent.opacity(0.15))
                .foregroundStyle(.primary)
                .font(.caption)
            }

            if showEndEditor {
                HStack(spacing: 12) {
                    Label("", systemImage: "clock.badge.checkmark")
                        .labelStyle(.iconOnly)
                        .foregroundStyle(.secondary)
                    DatePicker(
                        "",
                        selection: Binding(get: { localEnd }, set: { newVal in
                            localEnd = newVal
                            item.endTime = snapToSameDayPreservingHM(baseDay: item.day, newTime: newVal)
                            if item.endTime < item.startTime {
                                item.endTime = item.startTime
                                localEnd = item.endTime
                            }
                            try? context.save()
                        }),
                        displayedComponents: .hourAndMinute
                    )
                    .labelsHidden()
                    .datePickerStyle(.compact)
                    Spacer()
                }
            }
        }
        .onAppear {
            localStart = item.startTime
            localEnd = item.endTime
        }
    }

    private func snapToSameDayPreservingHM(baseDay: Date, newTime: Date) -> Date {
        let cal = Calendar.current
        let hm = cal.dateComponents([.hour, .minute, .second], from: newTime)
        let day = cal.startOfDay(for: baseDay)
        return cal.date(bySettingHour: hm.hour ?? 0, minute: hm.minute ?? 0, second: hm.second ?? 0, of: day) ?? newTime
    }

    private func attractionName(for id: UUID?) -> String? {
        guard let id else { return nil }
        let desc = FetchDescriptor<Attraction>(predicate: #Predicate { $0.id == id })
        return (try? context.fetch(desc))?.first?.name.text(for: language)
    }
}

// MARK: - CreateTripForm (kept minimal)

struct CreateTripForm: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var context
    var editing: Trip?

    @State private var title: String = ""
    @State private var startDate: Date = Date()
    @State private var endDate: Date = Calendar.current.date(byAdding: .day, value: 3, to: Date())!
    @State private var companionsText: String = ""

    var body: some View {
        NavigationStack {
            Form {
                Section("Basics") {
                    TextField("Trip title", text: $title)
                    DatePicker("Start", selection: $startDate, displayedComponents: .date)
                    DatePicker("End", selection: $endDate, in: startDate..., displayedComponents: .date)
                }
                Section("Companions") {
                    TextField("Comma separated", text: $companionsText)
                }
                if let editing {
                    Section("Delete") {
                        Button("Delete Trip", role: .destructive) {
                            context.delete(editing)
                            try? context.save()
                            dismiss()
                        }
                    }
                }
            }
            .navigationTitle(editing == nil ? "Create Trip" : "Edit Trip")
            .toolbar {
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") { save() }
                }
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
            }
            .onAppear {
                if let e = editing {
                    title = e.title
                    startDate = e.startDate
                    endDate = e.endDate
                    companionsText = e.companions.joined(separator: ", ")
                }
            }
        }
    }

    private func save() {
        let companions = companionsText
            .split(separator: ",")
            .map { $0.trimmingCharacters(in: .whitespaces) }

        if let editing {
            editing.title = title
            editing.startDate = startDate
            editing.endDate = endDate
            editing.companions = companions
        } else {
            let trip = Trip(
                title: title.isEmpty ? "Untitled Trip" : title,
                startDate: startDate,
                endDate: endDate,
                companions: companions
            )
            context.insert(trip)
        }
        try? context.save()
        dismiss()
    }
}
