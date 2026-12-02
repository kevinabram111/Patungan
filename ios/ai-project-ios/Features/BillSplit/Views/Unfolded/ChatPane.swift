//
//  ChatPane.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import SwiftUI
#if canImport(UIKit)
import UIKit
#endif

/// The chat side of the workspace: Paste, Try a sample and Scan on top, then Lines (how each line was read) or Edit (the editable text).
/// Typing re-reads only the changed lines, 1.5 s after typing stops.
/// When the last line is deleted from Lines, the pane switches back to Edit.
struct ChatPane: View {
    enum Mode: String, CaseIterable, Identifiable {
        case lines = "Lines"
        case edit = "Edit"

        var id: String { rawValue }
    }

    @Bindable var viewModel: BillSplitViewModel
    @State private var mode = Mode.edit

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("Patungan")
                .font(.largeTitle.bold())
                .accessibilityAddTraits(.isHeader)
                .padding([.horizontal, .top])

            ChatInputBar(showsClear: !viewModel.chatText.isEmpty, isScanning: viewModel.isScanningPhotos) { text in
                viewModel.paste(text)
                viewModel.read()
            } onSample: { sample in
                viewModel.loadSample(sample)
                viewModel.read()
            } onPhotos: { images in
                await viewModel.importPhotos(images)
                if viewModel.hasSplit {
                    mode = .lines
                }
            } onClear: {
                viewModel.clearChat()
                mode = .edit
            }
            .padding([.horizontal, .top])

            if case .unreadable(let failed, let total) = viewModel.photoScan {
                PhotoProblemBanner(failed: failed, total: total) {
                    viewModel.dismissPhotoProblem()
                }
                .padding([.horizontal, .top])
            }

            Picker("Chat view", selection: $mode) {
                ForEach(Mode.allCases) { mode in
                    Text(mode.rawValue).tag(mode)
                }
            }
            .pickerStyle(.segmented)
            .padding(.horizontal)
            .padding(.vertical, DS.Space.xs)

            switch mode {
            case .edit:
                VStack(alignment: .leading, spacing: DS.Space.s) {
                    ChatEditor(text: $viewModel.chatText)
                    if !viewModel.hasSplit && !viewModel.isReading {
                        SplitBillButton(viewModel: viewModel)
                    }
                }
                .padding([.horizontal, .bottom])
            case .lines:
                ChatLinesList(viewModel: viewModel)
            }
        }
        .padding(.trailing, DS.Space.xs)
        .onAppear {
            mode = viewModel.hasSplit ? .lines : .edit
        }
        .onChange(of: viewModel.hasSplit) { _, hasSplit in
            if hasSplit && mode == .edit && !viewModel.isReading {
                mode = .lines
            }
        }
        .onChange(of: viewModel.lines.isEmpty) { _, isEmpty in
            if isEmpty {
                mode = .edit
            }
        }
    }
}

/// The chat as bubbles in each sender's colour, with how each line was read. Tapping a bubble selects its item in the split, and the reverse.
/// Swipe a line to delete it, or press and hold for Edit line, Copy and Delete, so small fixes don't need the Edit tab.
/// The Undo toast for a deleted line sits on the root view, above both layouts.
private struct ChatLinesList: View {
    let viewModel: BillSplitViewModel
    @State private var editingLine: EditingLine?

    var body: some View {
        let selectedLine = viewModel.selectedLine
        let palette = PersonPalette(people: viewModel.bill.people)
        ScrollViewReader { proxy in
            List(viewModel.lines, id: \.number) { line in
                Button {
                    viewModel.selectLine(line.number)
                } label: {
                    ChatBubble(line: line, status: viewModel.bill.lineStatuses[line.number],
                               senderColor: palette.color(for: line.sender), isSelected: line.number == selectedLine)
                }
                .buttonStyle(.plain)
                .id(line.number)
                .listRowSeparator(.hidden)
                .listRowBackground(Color.clear)
                .listRowInsets(EdgeInsets(top: DS.Space.xxs, leading: DS.Space.m, bottom: DS.Space.xxs, trailing: DS.Space.m))
                .swipeActions(edge: .trailing, allowsFullSwipe: true) {
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        viewModel.deleteLine(line.number)
                    }
                }
                .contextMenu {
                    Button("Edit line", systemImage: "pencil") {
                        editingLine = EditingLine(number: line.number, text: ChatPreprocessor.display(line))
                    }
                    Button("Copy", systemImage: "doc.on.doc") {
                        copy(ChatPreprocessor.display(line))
                    }
                    Button("Delete", systemImage: "trash", role: .destructive) {
                        viewModel.deleteLine(line.number)
                    }
                }
            }
            .listStyle(.plain)
            .onChange(of: selectedLine) { _, line in
                guard let line else { return }
                withAnimation {
                    proxy.scrollTo(line, anchor: .center)
                }
            }
        }
        .sheet(item: $editingLine) { line in
            LineEditSheet(original: line.text) { text in
                viewModel.replaceLine(line.number, with: text)
            }
        }
    }

    private func copy(_ text: String) {
        #if canImport(UIKit)
        UIPasteboard.general.string = text
        #endif
    }
}

/// The line open in the Edit line sheet.
private struct EditingLine: Identifiable {
    var number: Int
    var text: String

    var id: Int { number }
}

/// Edits one chat line, sender included, without switching to the Edit tab. Saving reads only that line again.
private struct LineEditSheet: View {
    let onSave: (String) -> Void
    @State private var text: String
    @Environment(\.dismiss) private var dismiss

    init(original: String, onSave: @escaping (String) -> Void) {
        self.onSave = onSave
        _text = State(initialValue: original)
    }

    var body: some View {
        NavigationStack {
            Form {
                Section {
                    TextField("Name: message", text: $text, axis: .vertical)
                        .lineLimit(1...6)
                } footer: {
                    Text("Keep \"Name:\" at the start so the line stays with that person. Clearing the text deletes the line.")
                }
            }
            .navigationTitle("Edit line")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .cancellationAction) {
                    Button("Cancel") { dismiss() }
                }
                ToolbarItem(placement: .confirmationAction) {
                    Button("Save") {
                        onSave(text)
                        dismiss()
                    }
                }
            }
        }
        .presentationDetents([.medium])
    }
}

/// One chat line. A line with a sender is a bubble in their colour; a line without one (fees, a pasted receipt) is a small centred note.
private struct ChatBubble: View {
    let line: ChatLine
    let status: LineStatus?
    /// The sender's colour from the split, so a bubble and its person card match.
    let senderColor: Color?
    let isSelected: Bool

    var body: some View {
        if let sender = line.sender {
            let color = senderColor ?? .secondary
            VStack(alignment: .leading, spacing: DS.Space.xxs) {
                Text(sender)
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(color)
                HStack(alignment: .lastTextBaseline, spacing: DS.Space.xs) {
                    Text(line.text)
                        .foregroundStyle(status == .ignored ? .secondary : .primary)
                    StatusMark(status: status)
                }
                if case .unclear(let reason) = status {
                    Text(reason)
                        .font(.caption)
                        .foregroundStyle(DS.Colors.attention)
                } else if status == .edited {
                    // The split was changed by hand, so the line's own text no longer tells the whole story.
                    Text("Changed in the split")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
            .padding(.horizontal, DS.Space.s)
            .padding(.vertical, DS.Space.xs)
            .background(color.opacity(isSelected ? DS.Colors.personTintSelected : DS.Colors.personTint), in: BubbleShape())
            .overlay {
                if isSelected {
                    BubbleShape().stroke(color, lineWidth: 2)
                }
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.trailing, DS.Space.l + DS.Space.xs)
            .contentShape(Rectangle())
        } else {
            DSChip(text: line.text, isSelected: isSelected)
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity)
            .contentShape(Rectangle())
        }
    }
}

/// A small grey mark for how a line was read, orange only when the line needs a look.
private struct StatusMark: View {
    let status: LineStatus?

    var body: some View {
        Image(systemName: status?.systemImage ?? "circle.dotted")
            .font(.caption)
            .foregroundStyle(status?.tint ?? .secondary)
            .accessibilityLabel(status?.accessibilityName ?? "Not read yet")
    }
}

/// A rounded bubble with a smaller top-leading corner, where the sender's name sits.
private struct BubbleShape: Shape {
    func path(in rect: CGRect) -> Path {
        UnevenRoundedRectangle(topLeadingRadius: DS.Radius.bubbleTail, bottomLeadingRadius: DS.Radius.bubble,
                               bottomTrailingRadius: DS.Radius.bubble, topTrailingRadius: DS.Radius.bubble).path(in: rect)
    }
}
