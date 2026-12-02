//
//  ItemEditSheet.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI

/// Edits one item: name, quantity, price and who shares it, including people who aren't in the chat yet.
/// Saving marks the item as edited, so a re-read keeps it.
struct ItemEditSheet: View {
    @Environment(\.dismiss) private var dismiss
    @State private var draft: OrderItem
    @State private var unitPrice: Int?
    /// The bill's people plus anyone added here; adding someone also ticks them.
    @State private var people: [String]
    @State private var newPerson = ""
    private let original: OrderItem
    private let onSave: (OrderItem) -> Void
    private let onDelete: (OrderItem) -> Void

    init(item: OrderItem, people: [String], onSave: @escaping (OrderItem) -> Void, onDelete: @escaping (OrderItem) -> Void) {
        _draft = State(initialValue: item)
        _unitPrice = State(initialValue: item.unitPrice)
        original = item
        var everyone = people
        for owner in item.owners where !everyone.contains(owner) {
            everyone.append(owner)
        }
        _people = State(initialValue: everyone)
        self.onSave = onSave
        self.onDelete = onDelete
    }

    var body: some View {
        NavigationStack {
            Form {
                Section("Item") {
                    TextField("Name", text: $draft.name)
                    Stepper(value: $draft.quantity, in: 1...99) {
                        LabeledContent("Quantity", value: "\(draft.quantity)")
                    }
                    LabeledContent("Price each") {
                        TextField("Rp0", value: $unitPrice, format: .number)
                            .multilineTextAlignment(.trailing)
                            .keyboardType(.numberPad)
                    }
                    LabeledContent("Line total", value: RupiahFormatter.string(lineTotal))
                }
                Section {
                    ForEach(people, id: \.self) { person in
                        Toggle(person, isOn: ownerBinding(for: person))
                    }
                    HStack(spacing: DS.Space.s) {
                        TextField("Add someone", text: $newPerson)
                            .textInputAutocapitalization(.words)
                            .submitLabel(.done)
                            .onSubmit(addPerson)
                        Button("Add", systemImage: "plus.circle.fill", action: addPerson)
                            .labelStyle(.iconOnly)
                            .disabled(trimmedNewPerson.isEmpty)
                    }
                } header: {
                    Text("Shared by")
                } footer: {
                    Text(draft.owners.isEmpty
                         ? "Tick who had this, or add someone who isn't in the chat. A shared item is split equally."
                         : "A shared item is split equally between the people ticked here.")
                }
                if let line = draft.sourceLine {
                    Section {
                        LabeledContent("From chat line", value: "\(line)")
                    }
                }
                Section {
                    // Deleting doesn't ask first, because the Undo toast can bring the item back.
                    Button(role: .destructive) {
                        onDelete(original)
                        dismiss()
                    } label: {
                        Label("Delete item", systemImage: "trash")
                    }
                }
            }
            .navigationTitle(draft.name.isEmpty ? "Item" : draft.name)
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel", systemImage: "xmark") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save", systemImage: "checkmark") { save() }
                        .disabled(!canSave)
                }
            }
        }
    }

    private var lineTotal: Int? {
        if unitPrice == original.unitPrice && draft.quantity == original.quantity {
            return original.lineTotal
        }
        return unitPrice.map { $0 * draft.quantity }
    }

    private var canSave: Bool {
        !draft.owners.isEmpty && !draft.name.trimmingCharacters(in: .whitespaces).isEmpty
    }

    private var trimmedNewPerson: String {
        newPerson.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    /// Adds the typed name and ticks it; a name already in the list is ticked rather than added twice.
    private func addPerson() {
        let name = trimmedNewPerson
        guard !name.isEmpty else { return }
        let person = people.first { $0.lowercased() == name.lowercased() } ?? name
        if !people.contains(person) {
            people.append(person)
        }
        if !draft.owners.contains(person) {
            draft.owners.append(person)
        }
        newPerson = ""
    }

    private func ownerBinding(for person: String) -> Binding<Bool> {
        Binding {
            draft.owners.contains(person)
        } set: { isOn in
            if isOn {
                if !draft.owners.contains(person) { draft.owners.append(person) }
            } else {
                draft.owners.removeAll { $0 == person }
            }
        }
    }

    private func save() {
        var item = draft
        item.name = item.name.trimmingCharacters(in: .whitespaces)
        item.lineTotal = lineTotal
        onSave(item)
        dismiss()
    }
}
