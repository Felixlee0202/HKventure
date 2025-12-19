//
//  ChatPage.swift
//  HKventure
//

import SwiftUI
import SwiftData
import Foundation

struct ChatPage: View {
    @EnvironmentObject var app: AppState
    @Environment(\.modelContext) private var context

    // Newest conversations first
    @Query(sort: [SortDescriptor(\ChatModels.Conversation.updatedAt, order: .reverse)])
    private var threads: [ChatModels.Conversation]

    var body: some View {
        NavigationStack {
            List {
                Section {
                    ForEach(threads, id: \.id) { c in
                        NavigationLink(
                            c.title,
                            destination: ConversationView(conversation: c)
                        )
                    }
                    .onDelete { idx in
                        idx.forEach { context.delete(threads[$0]) }
                        try? context.save()
                    }
                }
            }
            .navigationTitle(LocalizationService.t("chat.title", app.language))
        }
    }
}

final class ChatViewModel: ObservableObject {
    @Published var input: String = ""

    func send(_ text: String, conversation: ChatModels.Conversation, context: ModelContext) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return }
        let msg = ChatModels.Message(sender: "You", text: trimmed)
        conversation.messages.append(msg)
        conversation.updatedAt = Date()
        context.insert(msg)
        try? context.save()
    }
}

struct ConversationView: View {
    @Environment(\.modelContext) private var context
    @StateObject private var vm = ChatViewModel()
    let conversation: ChatModels.Conversation

    var body: some View {
        VStack {
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(alignment: .leading, spacing: 8) {
                        ForEach(
                            conversation.messages.sorted(by: { $0.timestamp < $1.timestamp }),
                            id: \.id
                        ) { m in
                            HStack {
                                if m.sender == "You" { Spacer() }
                                VStack(alignment: .leading, spacing: 4) {
                                    Text(m.sender)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                    Text(m.text)
                                        .padding(10)
                                        .background(Color(.secondarySystemBackground))
                                        .clipShape(RoundedRectangle(cornerRadius: 10))
                                }
                                if m.sender != "You" { Spacer() }
                            }
                            .id(m.id)
                        }
                    }
                    .padding()
                }
                .onAppear { scrollToBottom(proxy) }
                .onChange(of: conversation.messages.count) { _, _ in
                    scrollToBottom(proxy)
                }
            }

            HBox(input: $vm.input) {
                vm.send(vm.input, conversation: conversation, context: context)
                vm.input = ""
            }
            .padding()
        }
        .navigationTitle(conversation.title)
        .background(Color(.systemGroupedBackground))
    }

    private func scrollToBottom(_ proxy: ScrollViewProxy) {
        if let last = conversation.messages.sorted(by: { $0.timestamp < $1.timestamp }).last {
            proxy.scrollTo(last.id, anchor: .bottom)
        }
    }
}

// Simple input row
private struct HBox: View {
    @Binding var input: String
    let send: () -> Void

    var body: some View {
        HStack {
            TextField("Message…", text: $input)
                .textFieldStyle(.roundedBorder)
            Button(action: send) {
                Image(systemName: "arrow.up.circle.fill")
                    .font(.title2)
                    .foregroundStyle(Color.accentColor)
            }
            .disabled(input.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
        }
    }
}

// MARK: - Cross-screen helper (single definition; do not duplicate elsewhere)

extension ModelContext {
    // Returns existing conversation for two users, or creates one.
    func directConversation(between userA: String, and userB: String) throws -> ChatModels.Conversation {
        let a = userA.trimmingCharacters(in: .whitespacesAndNewlines)
        let b = userB.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !a.isEmpty, !b.isEmpty else {
            throw NSError(domain: "Chat", code: 1, userInfo: [NSLocalizedDescriptionKey: "Empty participant name"])
        }
        let sorted = [a, b].sorted { $0.localizedCaseInsensitiveCompare($1) == .orderedAscending }
        let key = sorted.joined(separator: "|")

        let descriptor = FetchDescriptor<ChatModels.Conversation>(predicate: #Predicate { $0.participantsKey == key })
        if let existing = try? self.fetch(descriptor).first {
            return existing
        }

        let title: String = (a == "You") ? b : ((b == "You") ? a : "\(a) ↔ \(b)")
        let convo = ChatModels.Conversation(title: title, participantsKey: key, participantNames: sorted)
        insert(convo)
        try save()
        return convo
    }
}
