import TartibData
import SwiftUI

/// The add and edit sheet of every record type.
struct Editor<T: Item, Fields: View>: View {
    @EnvironmentObject private var model: AppModel
    @Environment(\.dismiss) private var dismiss
    @State private var item: T
    @State private var confirmDelete = false
    private let original: T
    private let title: String
    private let isValid: (T) -> Bool
    private let prepare: (inout T) -> Void
    private let fields: (Binding<T>) -> Fields

    init(_ item: T, title: String, isValid: @escaping (T) -> Bool, prepare: @escaping (inout T) -> Void = { _ in },
         @ViewBuilder fields: @escaping (Binding<T>) -> Fields) {
        _item = State(initialValue: item)
        original = item
        self.title = title
        self.isValid = isValid
        self.prepare = prepare
        self.fields = fields
    }

    private var isNew: Bool { !model.contains(original.id) }

    var body: some View {
        NavigationStack {
            Form {
                Group {
                    fields($item)
                    if !isNew {
                        Section {
                            Button(L.t("Удалить", "Нест кардан"), role: .destructive) { confirmDelete = true }
                                .accessibilityIdentifier("delete")
                        }
                    }
                }
                .listRowBackground(Theme.Palette.card)
            }
            .scrollContentBackground(.hidden)
            .scrollDismissesKeyboard(.interactively)
            .background(Theme.Palette.background)
            .navigationTitle(title)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button(L.t("Отмена", "Бекор")) {
                        if isNew { model.discardAttachments(of: original.id) }
                        dismiss()
                    }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button(L.t("Сохранить", "Сабт")) {
                        var result = item
                        prepare(&result)
                        model.save(result)
                        dismiss()
                    }
                    .disabled(!isValid(item))
                    .accessibilityIdentifier("save")
                }
            }
            .confirmationDialog(L.t("Переместить в корзину?", "Ба сабад гузаронида шавад?"), isPresented: $confirmDelete, titleVisibility: .visible) {
                Button(L.t("Удалить", "Нест кардан"), role: .destructive) {
                    model.trash(original)
                    dismiss()
                }
            }
        }
        // A swipe down would silently drop what was typed.
        .interactiveDismissDisabled()
        .presentationBackground(Theme.Palette.background)
        .preferredColorScheme(.light)
    }
}

extension AppModel {
    func contains(_ id: String) -> Bool {
        all.tasks.contains { $0.id == id } || all.projects.contains { $0.id == id } || all.clients.contains { $0.id == id }
            || all.stages.contains { $0.id == id } || all.interactions.contains { $0.id == id }
            || all.contents.contains { $0.id == id } || all.ideas.contains { $0.id == id }
            || all.money.contains { $0.id == id } || all.events.contains { $0.id == id }
            || all.habits?.contains { $0.id == id } == true
    }

    func discardAttachments(of ownerId: String) {
        for file in all.attachments where file.ownerId == ownerId { purge(file) }
    }
}
