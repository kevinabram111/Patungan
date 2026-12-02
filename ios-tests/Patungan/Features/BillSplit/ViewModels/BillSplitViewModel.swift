//
//  BillSplitViewModel.swift
//  ai-project-ios
//
//  Created by Kevin Abram on 22/11/26.
//

import Foundation
import Observation

/// The one ViewModel for both displays. It sits above the folded/unfolded branch, so opening or closing the Duo never resets the bill.
@Observable
final class BillSplitViewModel {
    /// Drives the progress view, banners and empty states.
    nonisolated enum ReadState: Equatable, Sendable {
        case idle
        case reading(started: Date, lineCount: Int)
        case updating
        case done(ReadSource)
        case fellBack(ReadSource, reason: UnavailableReason)
        case noOrders
        case tooLong(limit: Int)
        case failed(UnavailableReason)
    }

    /// The status chip: who reads the chat right now.
    nonisolated enum ReaderStatus: Equatable, Sendable {
        case dummy(DummyScenario)
        case checking
        case server(model: String)
        case serverNotReady(detail: String?)
        case offline(UnavailableReason)
    }

    /// The Scan button's state, kept apart from ReadState so a failed scan never hides a split that is already on screen.
    nonisolated enum PhotoScanState: Equatable, Sendable {
        case idle
        case scanning
        /// Some photos had no chat or receipt the app could read; the banner says how many.
        case unreadable(failed: Int, total: Int)
    }

    /// What the Undo toast can bring back. It lasts until the chat changes in another way, or a few seconds pass.
    nonisolated enum UndoAction: Equatable, Sendable {
        /// A chat line deleted from the Lines tab, with the chat and the bill as they were, so edits on that line come back too.
        case line(display: String, previousChat: String, previousBill: Bill)
        /// An item deleted in the split, with its place in the bill, its remembered deletion and its line's mark before.
        case item(OrderItem, index: Int, deleted: DeletedItem?, previousStatus: LineStatus?)

        var message: String {
            switch self {
            case .line(let display, _, _): return "Deleted \"\(display)\""
            case .item(let item, _, _, _): return "Deleted \(item.name)"
            }
        }
    }

    /// The folded flow's one pushed screen.
    nonisolated enum FoldedRoute: Hashable, Sendable {
        case result
    }

    // MARK: - State

    var chatText = ""
    /// A friendly name for the bill, e.g. "Makan siang"; it starts from the time of day and the user can rename it.
    var billName = BillSplitViewModel.defaultBillName()
    private(set) var bill = Bill.empty
    private(set) var readState = ReadState.idle
    private(set) var readerStatus: ReaderStatus
    private(set) var settings: ReaderSettings
    private(set) var photoScan = PhotoScanState.idle
    private(set) var undo: UndoAction?
    var selectedItemID: OrderItem.ID?
    /// The item whose edit sheet is open.
    var editingItem: OrderItem?
    var showingFees = false
    var issuesExpanded = false
    /// True when the folded flow shows the Result screen; derived from the bill, not stored in either layout.
    var showingResult = false

    /// Fees the user set by hand; until then, fees come from the chat.
    private var userFees: FeeSettings?

    @ObservationIgnored private var reader: any ChatReader
    @ObservationIgnored private var cache = LineReadingCache()
    /// Items deleted in the split, kept out of every re-read until their line's text changes.
    @ObservationIgnored private var deletedItems = Set<DeletedItem>()
    /// The chat's lines as of the last merge, so items and line marks can follow their lines when lines move.
    @ObservationIgnored private var linesAtLastMerge: [ChatLine] = []
    @ObservationIgnored private var readTask: Task<Void, Never>?
    @ObservationIgnored private var debounceTask: Task<Void, Never>?
    @ObservationIgnored private var scanGeneration = 0
    @ObservationIgnored private var generation = 0
    @ObservationIgnored private var lastSource: ReadSource?
    @ObservationIgnored private var lastFallbackReason: UnavailableReason?
    /// The chat text the current reading belongs to, so setting the text in code doesn't trigger a re-read.
    @ObservationIgnored private var textAtLastRead = ""
    private let dependencies: AppDependencies
    private let defaults: UserDefaults
    private let debounce: Duration

    init(dependencies: AppDependencies, defaults: UserDefaults = .standard, debounce: Duration = .milliseconds(1500)) {
        self.dependencies = dependencies
        self.defaults = defaults
        self.debounce = debounce
        let settings = ReaderSettings.load(from: defaults)
        self.settings = settings
        self.reader = dependencies.makeReader(for: settings)
        self.readerStatus = settings.mode == .dummy ? .dummy(settings.scenario) : .checking
    }

    // MARK: - Derived state

    var lines: [ChatLine] {
        ChatPreprocessor.lines(from: chatText)
    }

    var split: SplitResult {
        SplitCalculator.split(bill)
    }

    var issues: [BillIssue] {
        BillChecker.issues(in: bill, split: split, lines: lines)
    }

    var canRead: Bool {
        !chatText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && !isReading && !isScanningPhotos
    }

    var isScanningPhotos: Bool { photoScan == .scanning }

    var isReading: Bool {
        switch readState {
        case .reading, .updating: return true
        default: return false
        }
    }

    var hasSplit: Bool { !bill.isEmpty }

    /// The fees on screen: the user's own, or the ones found in the chat.
    var fees: FeeSettings {
        get { userFees ?? (hasSplit ? bill.fees : FeeParser.parse(lines).fees) }
        set {
            userFees = newValue
            bill.fees = newValue
        }
    }

    var foldedPath: [FoldedRoute] {
        get { showingResult && hasSplit ? [.result] : [] }
        set { showingResult = !newValue.isEmpty }
    }

    var selectedLine: Int? {
        bill.items.first { $0.id == selectedItemID }?.sourceLine
    }

    // MARK: - Chat intents

    func paste(_ text: String) {
        chatText = text
        startNewChat()
    }

    func loadSample(_ sample: SampleChat) {
        chatText = sample.text
        startNewChat()
    }

    func clearChat() {
        chatText = ""
        startNewChat()
    }

    /// Reads the whole chat (Split, Retry). Lines read before come from the cache.
    @discardableResult
    func read() -> Task<Void, Never> {
        debounceTask?.cancel()
        return startRead(onlyChangedLines: false)
    }

    /// Called on every edit. After a first read, the chat is re-read 1.5 s after typing stops, changed lines only.
    func chatTextDidChange() {
        guard chatText != textAtLastRead, hasSplit || isReading else { return }
        // Typing changes the chat, so an earlier Undo would no longer put back the right thing.
        undo = nil
        readTask?.cancel()
        debounceTask?.cancel()
        let delay = debounce
        debounceTask = Task { [weak self] in
            try? await Task.sleep(for: delay)
            guard !Task.isCancelled else { return }
            self?.startRead(onlyChangedLines: true)
        }
    }

    func cancelRead() {
        debounceTask?.cancel()
        readTask?.cancel()
        generation += 1
        if let lastSource, hasSplit {
            readState = .done(lastSource)
        } else {
            readState = .idle
        }
    }

    func retry() {
        read()
    }

    /// Forgets every cached reading and reads the whole chat again.
    @discardableResult
    func rereadAll() -> Task<Void, Never> {
        cache.removeAll()
        return read()
    }

    // MARK: - Line intents

    /// Deletes one line from the chat, from the Lines tab, and updates the split at once; the other lines' readings are kept.
    func deleteLine(_ number: Int) {
        guard let line = lines.first(where: { $0.number == number }),
              let updated = Self.replacingLine(number, with: nil, in: chatText) else { return }
        let previousChat = chatText
        let previousBill = bill
        applyLineChange(updated)
        undo = .line(display: ChatPreprocessor.display(line), previousChat: previousChat, previousBill: previousBill)
    }

    /// Brings back what was deleted last: a chat line, or an item in the split with its edits.
    func performUndo() {
        guard let action = undo else { return }
        undo = nil
        switch action {
        case .line(_, let previousChat, let previousBill):
            // The chat and the bill go back exactly as they were; every line's reading is still cached, so nothing is read again.
            debounceTask?.cancel()
            readTask?.cancel()
            generation += 1
            chatText = previousChat
            textAtLastRead = previousChat
            bill = previousBill
            linesAtLastMerge = lines
            if let lastSource {
                readState = .done(lastSource)
            }
        case .item(let item, let index, let deleted, let previousStatus):
            if let deleted {
                deletedItems.remove(deleted)
            }
            bill.items.insert(item, at: min(index, bill.items.count))
            if let line = item.sourceLine {
                bill.lineStatuses[line] = previousStatus
            }
            addPeople(from: item)
            bill.reconcileEditedLines()
            selectedItemID = item.id
        }
    }

    /// Hides the Undo toast.
    func dismissUndo() {
        undo = nil
    }

    /// Replaces one line's text, from the Lines tab; only that line is read again. Empty text deletes the line.
    func replaceLine(_ number: Int, with text: String) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty {
            deleteLine(number)
            return
        }
        guard let updated = Self.replacingLine(number, with: trimmed, in: chatText) else { return }
        applyLineChange(updated)
        undo = nil
    }

    /// Replaces, or with nil removes, a numbered chat line in the raw chat text.
    /// Lines are counted the way ChatPreprocessor numbers them, skipping empty lines, and an edited line keeps its WhatsApp timestamp.
    static func replacingLine(_ number: Int, with newText: String?, in chat: String) -> String? {
        var raw = chat.split(omittingEmptySubsequences: false, whereSeparator: \.isNewline).map(String.init)
        var count = 0
        for index in raw.indices {
            let stripped = raw[index].replacing(#/^\[[^\]]*\]\s*/#, with: "")
            guard !stripped.trimmingCharacters(in: .whitespaces).isEmpty else { continue }
            count += 1
            guard count == number else { continue }
            if let newText {
                let timestamp = raw[index].firstMatch(of: #/^\[[^\]]*\]\s*/#).map { String($0.0) } ?? ""
                raw[index] = timestamp + newText
            } else {
                raw.remove(at: index)
            }
            return raw.joined(separator: "\n")
        }
        return nil
    }

    private func applyLineChange(_ text: String) {
        guard text != chatText else { return }
        debounceTask?.cancel()
        chatText = text
        startRead(onlyChangedLines: true)
    }

    // MARK: - Photo intents

    /// Scans chat screenshots and receipt photos, in the order picked, adds them to the chat and reads it again.
    /// Screenshots go at the end of the chat without repeating overlapping messages; a receipt goes at the top.
    func importPhotos(_ images: [Data]) async {
        guard !images.isEmpty else { return }
        scanGeneration += 1
        let current = scanGeneration
        photoScan = .scanning

        var scanned: [[RecognizedText]] = []
        var failed = 0
        for image in images {
            do {
                let texts = try await dependencies.textScanner.scan(image)
                scanned.append(texts)
            } catch {
                failed += 1
            }
            guard scanGeneration == current else { return }
        }

        // The photos are added to the chat as it is now, so anything typed during the scan is kept.
        var chat = chatText
        for texts in scanned {
            if let updated = PhotoImporter.add(texts, to: chat) {
                chat = updated
            } else {
                failed += 1
            }
        }
        photoScan = failed > 0 ? .unreadable(failed: failed, total: images.count) : .idle
        guard chat != chatText else { return }
        undo = nil
        chatText = chat
        await read().value
    }

    /// Hides the "Couldn't read that photo" banner.
    func dismissPhotoProblem() {
        photoScan = .idle
    }

    // MARK: - Bill intents

    func update(_ item: OrderItem) {
        guard let index = bill.items.firstIndex(where: { $0.id == item.id }) else { return }
        var edited = item
        edited.editedByUser = true
        bill.items[index] = edited
        addPeople(from: edited)
        bill.reconcileEditedLines()
    }

    /// Deletes an item from the split. It stays deleted through re-reads, and the Undo toast can bring it back with its edits.
    func delete(_ item: OrderItem) {
        guard let index = bill.items.firstIndex(where: { $0.id == item.id }) else { return }
        let removed = bill.items[index]
        var deleted: DeletedItem?
        if let line = lines.first(where: { $0.number == removed.sourceLine }) {
            let key = DeletedItem(lineKey: DeletedItem.lineKey(for: line), name: removed.name)
            if deletedItems.insert(key).inserted {
                deleted = key
            }
        }
        let previousStatus = removed.sourceLine.flatMap { bill.lineStatuses[$0] }
        bill.items.remove(at: index)
        if selectedItemID == removed.id { selectedItemID = nil }
        // A line whose last item was deleted in the split shows as changed, not as still read.
        if let line = removed.sourceLine, bill.items(fromLine: line).isEmpty {
            bill.lineStatuses[line] = .edited
        }
        bill.reconcileEditedLines()
        undo = .item(removed, index: index, deleted: deleted, previousStatus: previousStatus)
    }

    func setOwners(_ owners: [String], for item: OrderItem) {
        var changed = item
        changed.owners = owners
        update(changed)
    }

    func select(_ itemID: OrderItem.ID?) {
        selectedItemID = itemID
    }

    /// Selecting a chat line selects its first item.
    func selectLine(_ number: Int) {
        selectedItemID = bill.items(fromLine: number).first?.id
    }

    func edit(_ itemID: OrderItem.ID) {
        editingItem = bill.items.first { $0.id == itemID }
    }

    func resetFeesToChat() {
        userFees = nil
        bill.fees = FeeParser.parse(lines).fees
    }

    func summaryText() -> String {
        SummaryFormatter.text(for: split, title: billName,
                              unclaimedTotal: bill.unclaimedItems.compactMap(\.lineTotal).reduce(0, +))
    }

    func renameBill(_ name: String) {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        billName = trimmed.isEmpty ? Self.defaultBillName() : trimmed
    }

    /// Renames a person everywhere: their chat lines, their items and the bill, without reading the chat again.
    /// This is how the other person in a one-to-one screenshot ("Teman") or "Aku" gets a real name; renaming to an existing name merges the two.
    func renamePerson(_ old: String, to newName: String) {
        guard let name = ScreenshotChatParser.cleanName(newName), name != old else { return }
        chatText = Self.renamingSender(old, to: name, in: chatText)
        textAtLastRead = chatText
        cache.renameSender(old, to: name)
        deletedItems = Set(deletedItems.map { deleted in
            guard deleted.lineKey.hasPrefix(old + "|") else { return deleted }
            return DeletedItem(lineKey: name + "|" + deleted.lineKey.dropFirst(old.count + 1), name: deleted.name)
        })
        linesAtLastMerge = lines
        undo = nil
        bill.people = Self.unique(bill.people.map { $0 == old ? name : $0 })
        for index in bill.items.indices {
            bill.items[index].owners = Self.unique(bill.items[index].owners.map { $0 == old ? name : $0 })
        }
    }

    /// Rewrites "Old: message" lines as "New: message", keeping any WhatsApp timestamp in front.
    static func renamingSender(_ old: String, to new: String, in chat: String) -> String {
        chat.split(separator: "\n", omittingEmptySubsequences: false).map { substring in
            let line = String(substring)
            guard let match = line.firstMatch(of: #/^(\[[^\]]*\]\s*)?([A-Za-z][A-Za-z'.]*(?: [A-Za-z][A-Za-z'.]*){0,2})(\s*:)/#),
                  String(match.2) == old else { return line }
            return String(match.1 ?? "") + new + String(match.3) + String(line[match.range.upperBound...])
        }
        .joined(separator: "\n")
    }

    private static func unique(_ names: [String]) -> [String] {
        var seen = Set<String>()
        return names.filter { seen.insert($0).inserted }
    }

    /// "Sarapan" in the morning, "Makan siang" at midday, "Ngemil sore" in the afternoon and "Makan malam" in the evening.
    static func defaultBillName(at date: Date = Date(), calendar: Calendar = .current) -> String {
        switch calendar.component(.hour, from: date) {
        case 4..<11: return "Sarapan"
        case 11..<15: return "Makan siang"
        case 15..<18: return "Ngemil sore"
        default: return "Makan malam"
        }
    }

    // MARK: - Reader toggle

    func setMode(_ mode: ReaderMode) {
        guard mode != settings.mode else { return }
        settings.mode = mode
        applySettings()
    }

    func setScenario(_ scenario: DummyScenario) {
        guard scenario != settings.scenario else { return }
        settings.scenario = scenario
        applySettings()
    }

    /// Updates the status chip. Dummy mode answers at once; backend mode asks GET /v1/health.
    func refreshStatus() async {
        switch settings.mode {
        case .dummy:
            readerStatus = .dummy(settings.scenario)
        case .backend:
            readerStatus = .checking
            let health = await dependencies.remoteReader().health()
            guard settings.mode == .backend else { return }
            switch health {
            case .ready(let model):
                readerStatus = .server(model: model)
            case .notReady(_, let detail):
                readerStatus = .serverNotReady(detail: detail)
            case .incompatible(let version):
                readerStatus = .offline(.incompatibleServer(schemaVersion: version))
            case .unreachable(let reason):
                readerStatus = .offline(reason)
            }
        }
    }

    // MARK: - Reading

    private func applySettings() {
        settings.save(to: defaults)
        reader = dependencies.makeReader(for: settings)
        cache.removeAll()
        Task { await refreshStatus() }
    }

    private func startNewChat() {
        billName = Self.defaultBillName()
        debounceTask?.cancel()
        readTask?.cancel()
        generation += 1
        bill = .empty
        userFees = nil
        selectedItemID = nil
        editingItem = nil
        showingResult = false
        issuesExpanded = false
        lastSource = nil
        lastFallbackReason = nil
        textAtLastRead = chatText
        readState = .idle
        scanGeneration += 1
        photoScan = .idle
        undo = nil
        deletedItems.removeAll()
        linesAtLastMerge = []
    }

    @discardableResult
    private func startRead(onlyChangedLines: Bool) -> Task<Void, Never> {
        readTask?.cancel()
        generation += 1
        let current = generation
        let lines = self.lines
        textAtLastRead = chatText

        guard !lines.isEmpty else {
            bill = .empty
            readState = .idle
            return Task {}
        }
        let limit = dependencies.backend.maxLines
        guard lines.count <= limit else {
            readState = .tooLong(limit: limit)
            return Task {}
        }

        let toRead = onlyChangedLines ? cache.missing(in: lines) : lines
        readState = hasSplit ? .updating : .reading(started: Date(), lineCount: toRead.count)
        let reader = self.reader

        let task = Task { [weak self] in
            do {
                var result: ReaderResult?
                if !toRead.isEmpty {
                    result = try await reader.read(toRead)
                }
                guard let self, self.generation == current else { return }
                self.finishRead(lines: lines, readLines: toRead, result: result)
            } catch is CancellationError {
                return
            } catch let error as ChatReaderError {
                guard let self, self.generation == current else { return }
                switch error {
                case .inputTooLarge(let lineLimit):
                    self.readState = .tooLong(limit: lineLimit)
                case .unavailable(let reason):
                    self.readState = .failed(reason)
                }
            } catch {
                guard let self, self.generation == current else { return }
                self.readState = .failed(.serverError(code: "unexpected"))
            }
        }
        readTask = task
        return task
    }

    private func finishRead(lines: [ChatLine], readLines: [ChatLine], result: ReaderResult?) {
        if let result {
            cache.store(result.reading, for: readLines)
            lastSource = result.source
            lastFallbackReason = result.fellBackBecause
        }
        let reading = ChatReading(lines: lines.map { cache.reading(for: $0) ?? .empty(line: $0.number) })
        var fresh = OrderResolver.resolve(lines, reading)
        if let userFees {
            fresh.fees = userFees
        }
        // Lines may have moved since the last merge (a line deleted above, a receipt added on top), so items follow their lines first.
        bill.remapLines(from: linesAtLastMerge, to: lines)
        linesAtLastMerge = lines
        bill = BillMerger.merge(new: fresh, old: bill)
        // Items the user deleted stay deleted, and items they edited survive the merge, so their lines keep showing as changed.
        bill.removeDeletedItems(deletedItems, lines: lines)
        bill.reconcileEditedLines()
        if let selectedItemID, !bill.items.contains(where: { $0.id == selectedItemID }) {
            self.selectedItemID = nil
        }

        let source = lastSource ?? .rules
        if bill.isEmpty {
            readState = .noOrders
            showingResult = false
        } else {
            if let reason = lastFallbackReason {
                readState = .fellBack(source, reason: reason)
            } else {
                readState = .done(source)
            }
            showingResult = true
        }
    }

    private func addPeople(from item: OrderItem) {
        for owner in item.owners where !bill.people.contains(owner) {
            bill.people.append(owner)
        }
    }
}
