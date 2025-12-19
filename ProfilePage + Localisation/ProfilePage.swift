//
//  ProfilePage.swift
//  HKventure
//
//  Created by You on 16/11/2025.
//

import SwiftUI
import PhotosUI

struct ProfilePage: View {
    @EnvironmentObject var app: AppState
    @EnvironmentObject var authViewModel: AuthViewModel

    // Persist selections
    @AppStorage("profile.preferredLanguage") private var storedLanguageRaw: String = ""
    @AppStorage("profile.avatarFilename") private var avatarFilename: String = ""

    // UI state
    @State private var selectedItem: PhotosPickerItem? = nil
    @State private var avatarImage: UIImage? = nil
    @State private var errorMessage: String?

    // Edit sheet state
    @State private var isEditingProfile = false
    @State private var draftUsername: String = ""
    @State private var draftSelectedItem: PhotosPickerItem? = nil
    @State private var draftImage: UIImage? = nil

    // Languages that match Strings.swift
    private let supportedLanguages: [Language] = [.en, .zh, .es, .fr, .de]

    var body: some View {
        Form {
            // Profile photo + Name + Email
            Section(header: Text(localized("profile.header"))) {
                HStack(alignment: .center, spacing: 16) {
                    ZStack {
                        if let img = avatarImage {
                            Image(uiImage: img)
                                .resizable()
                                .scaledToFill()
                                .frame(width: 88, height: 88)
                                .clipShape(Circle())
                                .overlay(Circle().stroke(Color.gray.opacity(0.2), lineWidth: 1))
                        } else {
                            Circle()
                                .fill(Color.gray.opacity(0.12))
                                .frame(width: 88, height: 88)
                                .overlay(
                                    Image(systemName: "person.fill")
                                        .font(.system(size: 36, weight: .regular))
                                        .foregroundStyle(.secondary)
                                )
                        }
                    }

                    VStack(alignment: .leading, spacing: 8) {
                        // Username display
                        if let name = authViewModel.currentUser?.username, !name.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "person.fill")
                                    .foregroundStyle(.primary)
                                Text(name)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                    .lineLimit(1)
                                    .truncationMode(.tail)
                            }
                            .accessibilityLabel("Username")
                            .accessibilityValue(name)
                        } else {
                            HStack(spacing: 6) {
                                Image(systemName: "person.fill")
                                    .foregroundStyle(.secondary)
                                Text(localized("profile.no.username"))
                                    .font(.headline)
                                    .foregroundStyle(.secondary)
                                    .italic()
                            }
                            .accessibilityLabel("Username")
                            .accessibilityValue(localized("profile.no.username"))
                        }

                        // Email display
                        if let email = authViewModel.currentUser?.email, !email.isEmpty {
                            HStack(spacing: 6) {
                                Image(systemName: "envelope.fill")
                                    .foregroundStyle(.secondary)
                                Text(email)
                                    .foregroundStyle(.secondary)
                                    .font(.subheadline)
                                    .lineLimit(1)
                                    .truncationMode(.middle)
                            }
                            .accessibilityLabel("Email")
                            .accessibilityValue(email)
                        } else {
                            Text(localized("profile.no.email"))
                                .foregroundStyle(.secondary)
                                .font(.subheadline)
                                .italic()
                        }

                        // Edit Profile button (sheet) — moved below email
                        Button {
                            openEditProfile()
                        } label: {
                            Label(localized("profile.edit"), systemImage: "pencil")
                        }
                        .buttonStyle(.bordered)
                        .padding(.top, 2)
                    }
                }
                .padding(.vertical, 4)
            }

            // Language
            Section(header: Text(localized("language.header"))) {
                Picker(localized("language.picker.label"), selection: bindingForLanguage()) {
                    ForEach(supportedLanguages, id: \.self) { lang in
                        Text(displayName(for: lang)).tag(lang)
                    }
                }
                .onChange(of: app.language) { _, newValue in
                    storedLanguageRaw = newValue.rawValue
                }
            }

            // Errors
            if let error = errorMessage {
                Section {
                    Text(error)
                        .foregroundStyle(.red)
                        .font(.footnote)
                }
            }
        }
        .navigationTitle(localized("profile.title"))
        .onAppear {
            if let restored = Language(rawValue: storedLanguageRaw), restored != app.language {
                app.language = restored
            }
            loadAvatarFromDisk()
        }
        .onChange(of: selectedItem) { _, newItem in
            guard let item = newItem else { return }
            Task { await importPhoto(from: item) }
        }
        .sheet(isPresented: $isEditingProfile) {
            NavigationStack {
                Form {
                    // Preview avatar in editor
                    Section {
                        HStack(spacing: 16) {
                            ZStack {
                                if let preview = draftImage ?? avatarImage {
                                    Image(uiImage: preview)
                                        .resizable()
                                        .scaledToFill()
                                        .frame(width: 88, height: 88)
                                        .clipShape(Circle())
                                        .overlay(Circle().stroke(Color.gray.opacity(0.2), lineWidth: 1))
                                } else {
                                    Circle()
                                        .fill(Color.gray.opacity(0.12))
                                        .frame(width: 88, height: 88)
                                        .overlay(
                                            Image(systemName: "person.fill")
                                                .font(.system(size: 36, weight: .regular))
                                                .foregroundStyle(.secondary)
                                        )
                                }
                            }

                            VStack(alignment: .leading, spacing: 10) {
                                PhotosPicker(selection: $draftSelectedItem, matching: .images) {
                                    Label(localized("profile.edit.pick.photo"), systemImage: "photo.on.rectangle")
                                }
                                .buttonStyle(.bordered)

                                if (avatarImage != nil) || (draftImage != nil) {
                                    Button(role: .destructive) {
                                        draftImage = nil
                                    } label: {
                                        Label(localized("profile.edit.remove.photo"), systemImage: "trash")
                                    }
                                }
                            }
                        }
                        .padding(.vertical, 4)
                    }

                    // Username field
                    Section(header: Text(localized("profile.username.header"))) {
                        TextField(localized("profile.username.placeholder"), text: $draftUsername)
                            .textInputAutocapitalization(.words)
                            .autocorrectionDisabled(false)
                    }
                }
                .navigationTitle(localized("profile.edit.title"))
                .navigationBarTitleDisplayMode(.inline)
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(localized("common.cancel")) { isEditingProfile = false }
                    }
                    ToolbarItem(placement: .confirmationAction) {
                        Button(localized("common.save")) { applyProfileEdits() }
                            .disabled(draftUsername.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                    }
                }
                .onChange(of: draftSelectedItem) { _, newItem in
                    guard let item = newItem else { return }
                    Task { await importDraftPhoto(from: item) }
                }
            }
        }
    }
}

// MARK: - Image Handling

private extension ProfilePage {
    func importPhoto(from item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                let savedFilename = saveImageToDocuments(image: image)
                if !savedFilename.isEmpty {
                    avatarFilename = savedFilename
                    avatarImage = image
                    errorMessage = nil
                } else {
                    errorMessage = localized("error.save.image")
                }
            } else {
                errorMessage = localized("error.read.image")
            }
        } catch {
            errorMessage = "\(localized("error.import.image")): \(error.localizedDescription)"
        }
    }

    func importDraftPhoto(from item: PhotosPickerItem) async {
        do {
            if let data = try await item.loadTransferable(type: Data.self),
               let image = UIImage(data: data) {
                draftImage = image
            }
        } catch {
            // optional ephemeral error
        }
    }

    func saveImageToDocuments(image: UIImage) -> String {
        let targetMaxDimension: CGFloat = 1024
        let scaled = imageByScaling(image, maxDimension: targetMaxDimension)
        guard let data = scaled.jpegData(compressionQuality: 0.9) ?? image.pngData() else {
            errorMessage = localized("error.encode.image")
            return ""
        }
        let filename = "avatar-\(UUID().uuidString).jpg"
        let url = documentsURL().appendingPathComponent(filename)
        do {
            try data.write(to: url, options: .atomic)
            if !avatarFilename.isEmpty {
                let oldURL = documentsURL().appendingPathComponent(avatarFilename)
                try? FileManager.default.removeItem(at: oldURL)
            }
            return filename
        } catch {
            errorMessage = "\(localized("error.save.image")): \(error.localizedDescription)"
            return ""
        }
    }

    func loadAvatarFromDisk() {
        guard !avatarFilename.isEmpty else {
            avatarImage = nil
            return
        }
        let url = documentsURL().appendingPathComponent(avatarFilename)
        if let data = try? Data(contentsOf: url), let img = UIImage(data: data) {
            avatarImage = img
        } else {
            avatarImage = nil
        }
    }

    func removeAvatar() {
        if !avatarFilename.isEmpty {
            let url = documentsURL().appendingPathComponent(avatarFilename)
            try? FileManager.default.removeItem(at: url)
        }
        avatarFilename = ""
        avatarImage = nil
    }

    func documentsURL() -> URL {
        FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
    }

    func imageByScaling(_ image: UIImage, maxDimension: CGFloat) -> UIImage {
        let size = image.size
        let maxSide = max(size.width, size.height)
        guard maxSide > maxDimension else { return image }
        let scale = maxDimension / maxSide
        let newSize = CGSize(width: size.width * scale, height: size.height * scale)
        let format = UIGraphicsImageRendererFormat()
        format.scale = UIScreen.main.scale
        let renderer = UIGraphicsImageRenderer(size: newSize, format: format)
        return renderer.image { _ in
            image.draw(in: CGRect(origin: .zero, size: newSize))
        }
    }
}

// MARK: - Apply Edits

private extension ProfilePage {
    func openEditProfile() {
        draftUsername = authViewModel.currentUser?.username ?? ""
        draftSelectedItem = nil
        draftImage = nil
        isEditingProfile = true
    }

    func applyProfileEdits() {
        let trimmed = draftUsername.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            authViewModel.updateProfile(username: trimmed)
        }

        if let newImage = draftImage {
            let savedFilename = saveImageToDocuments(image: newImage)
            if !savedFilename.isEmpty {
                avatarFilename = savedFilename
                avatarImage = newImage
            }
        } else if avatarImage != nil && (draftImage == nil) && (draftSelectedItem == nil) {
            removeAvatar()
        }

        isEditingProfile = false
    }
}

// MARK: - Localization and Language Helpers

private extension ProfilePage {
    func bindingForLanguage() -> Binding<Language> {
        Binding<Language>(
            get: { app.language },
            set: { newLang in
                app.language = newLang
                storedLanguageRaw = newLang.rawValue
            }
        )
    }

    func displayName(for language: Language) -> String {
        switch language {
        case .en: return "English"
        case .zh: return "中文"
        case .es: return "Español"
        case .fr: return "Français"
        case .de: return "Deutsch"
        }
    }

    func localized(_ key: String) -> String {
        Strings.localized[key]?[app.language] ?? fallbackForKey(key)
    }

    func fallbackForKey(_ key: String) -> String {
        switch key {
        case "profile.title": return "Profile"
        case "profile.header": return "Profile"
        case "profile.edit": return "Edit Profile"
        case "profile.edit.title": return "Edit Profile"
        case "profile.edit.pick.photo": return "Choose Photo"
        case "profile.edit.remove.photo": return "Remove Photo"
        case "profile.username.header": return "Username"
        case "profile.username.placeholder": return "Enter username"
        case "language.header": return "Language"
        case "language.picker.label": return "Preferred Language"
        case "common.cancel": return "Cancel"
        case "common.save": return "Save"
        case "error.read.image": return "Failed to read the selected image."
        case "error.encode.image": return "Could not encode image."
        case "error.save.image": return "Failed to save image"
        case "error.import.image": return "Image import failed"
        case "profile.no.email": return "No email"
        case "profile.no.username": return "No username"
        default: return key
        }
    }
}

// MARK: - Preview

#Preview {
    NavigationStack {
        ProfilePage()
            .environmentObject(AppState())
            .environmentObject(AuthViewModel())
    }
}
