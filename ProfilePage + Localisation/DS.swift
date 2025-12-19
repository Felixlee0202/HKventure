//
//  DS.swift
//  HKventure
//
//  Created by Lee Long Kwan on 16/11/2025.
//

import SwiftUI

struct DS {
    static let corner: CGFloat = 14
    static let spacing: CGFloat = 12
    static let bg = Color.black
    static let card = Color(white: 0.14)
    static let accent = Color(red: 0.97, green: 0.45, blue: 0.27)
    static let text = Color.white

    // Optional variants
    static let accentContrast = Color.white
    static let destructive = Color.red
}

// MARK: - HKButton

enum HKButtonStyleVariant {
    case filled       // accent-filled (default)
    case bordered     // bordered with accent
    case plain        // text-only with accent tint
}

struct HKButton: View {
    let title: String
    var systemImage: String? = nil
    var variant: HKButtonStyleVariant = .filled
    var action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                if let s = systemImage {
                    Image(systemName: s)
                        .imageScale(.medium)
                        .font(.body)
                }
                Text(title)
                    .font(.headline)
                    .fontWeight(.semibold)
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)
            }
            .padding(.vertical, 12)
            .padding(.horizontal, 16)
            .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
            .modifier(HKButtonVisual(variant: variant))
        }
        // No .buttonStyle dependency on newer APIs; visuals handled in modifier
    }
}

private struct HKButtonVisual: ViewModifier {
    let variant: HKButtonStyleVariant

    func body(content: Content) -> some View {
        switch variant {
        case .filled:
            content
                .foregroundStyle(DS.accentContrast)
                .background(DS.accent)
                .clipShape(RoundedRectangle(cornerRadius: DS.corner))
        case .bordered:
            content
                .foregroundStyle(DS.accent)
                .background(
                    RoundedRectangle(cornerRadius: DS.corner)
                        .stroke(DS.accent, lineWidth: 1.0)
                )
        case .plain:
            content
                .foregroundStyle(DS.accent)
        }
    }
}

// MARK: - HKTextField

struct HKTextField: View {
    let placeholder: String
    @Binding var text: String
    var body: some View {
        TextField(placeholder, text: $text)
            .textInputAutocapitalization(.sentences)
            .padding(12)
            .background(DS.card)
            .clipShape(RoundedRectangle(cornerRadius: DS.corner))
            .foregroundStyle(DS.text)
    }
}

// MARK: - HKSectionHeader

struct HKSectionHeader: View {
    let title: String
    var body: some View {
        HStack {
            Text(title).font(.headline)
            Spacer()
        }
        .padding(.vertical, 6)
    }
}

// MARK: - Time Range Row

struct HKTimeRangeRow: View {
    let startLabel: String
    let endLabel: String

    @Binding var start: Date
    @Binding var end: Date

    var enforceOrder: Bool = true

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text(startLabel)
                Spacer()
                DatePicker(
                    "",
                    selection: Binding(
                        get: { start },
                        set: { newValue in
                            start = newValue
                            if enforceOrder && end < start {
                                end = start
                            }
                        }
                    ),
                    displayedComponents: [.hourAndMinute]
                )
                .labelsHidden()
            }
            .accessibilityElement(children: .combine)

            HStack {
                Text(endLabel)
                Spacer()
                DatePicker(
                    "",
                    selection: Binding(
                        get: { end },
                        set: { newValue in
                            end = enforceOrder ? max(newValue, start) : newValue
                        }
                    ),
                    in: start...,
                    displayedComponents: [.hourAndMinute]
                )
                .labelsHidden()
            }
            .accessibilityElement(children: .combine)
        }
        .padding(12)
        .background(DS.card)
        .clipShape(RoundedRectangle(cornerRadius: DS.corner))
    }
}

// MARK: - Date Extensions

private let sharedShortDateFormatter: DateFormatter = {
    let f = DateFormatter()
    f.dateStyle = .medium
    f.timeStyle = .none
    return f
}()

extension Date {
    func short() -> String {
        sharedShortDateFormatter.string(from: self)
    }
}
