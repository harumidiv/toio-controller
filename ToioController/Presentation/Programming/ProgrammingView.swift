//
//  ProgrammingView.swift
//  ToioController
//

import SwiftUI

// MARK: - 画面の状態

/// 作っているプログラムと実行の状態
@MainActor
@Observable
final class ProgrammingModel {
    var program: BlockProgram {
        didSet { storage.workingProgram = program }
    }

    /// 名前を付けて保存したプログラム
    private(set) var savedPrograms: [SavedProgram] {
        didSet { storage.savedPrograms = savedPrograms }
    }

    /// 作業中のプログラムをどの保存したプログラムから開いたか
    private(set) var openedProgramID: UUID? {
        didSet { storage.openedProgramID = openedProgramID }
    }

    let runner: ProgramRunner
    /// ドラッグ中のブロックを落とすと入る位置(差し込み線を出す)
    var dropTarget: InsertionPoint?
    /// 画面の下に出すお知らせ。countが増えるたびに出す
    private(set) var notice = Notice(message: "", isError: false, count: 0)

    struct Notice: Equatable {
        var message: String
        var isError: Bool
        var count: Int
    }

    @ObservationIgnored private let storage: ProgramStorage

    init(storage: ProgramStorage, runner: ProgramRunner) {
        self.storage = storage
        program = storage.workingProgram
        savedPrograms = storage.savedPrograms
        openedProgramID = storage.openedProgramID
        self.runner = runner
        // 開いていたプログラムが消されていたら、どれも開いていないことにする
        if let id = openedProgramID, !savedPrograms.contains(where: { $0.id == id }) {
            openedProgramID = nil
        }
    }

    // MARK: 保存

    /// 作業中のプログラムを開いた元の保存したプログラム
    var openedProgram: SavedProgram? {
        savedPrograms.first { $0.id == openedProgramID }
    }

    /// 作業中のプログラムに、どこにも保存していない変更があるか
    var hasUnsavedChanges: Bool {
        !program.blocks.isEmpty && openedProgram?.program != program
    }

    /// 新しい順に並べた保存したプログラム
    var sortedSavedPrograms: [SavedProgram] {
        savedPrograms.sorted { $0.updatedAt > $1.updatedAt }
    }

    /// 保存する時に最初に入れておく名前
    var suggestedName: String {
        if let openedProgram {
            return openedProgram.name
        }
        let names = Set(savedPrograms.map(\.name))
        var number = savedPrograms.count + 1
        while names.contains(R.string.localizeString.programmingSaveDefaultName(number)) {
            number += 1
        }
        return R.string.localizeString.programmingSaveDefaultName(number)
    }

    func saveAsNew(name: String) {
        let saved = SavedProgram(name: normalized(name), program: program, updatedAt: Date())
        savedPrograms.append(saved)
        openedProgramID = saved.id
        showNotice(R.string.localizeString.programmingSaveDone(), isError: false)
    }

    /// 開いた元の保存したプログラムに上書きする
    func overwrite(name: String) {
        guard let index = savedPrograms.firstIndex(where: { $0.id == openedProgramID }) else {
            saveAsNew(name: name)
            return
        }
        savedPrograms[index].name = normalized(name)
        savedPrograms[index].program = program
        savedPrograms[index].updatedAt = Date()
        showNotice(R.string.localizeString.programmingSaveDone(), isError: false)
    }

    func open(_ saved: SavedProgram) {
        program = saved.program
        openedProgramID = saved.id
    }

    func deleteSaved(id: UUID) {
        savedPrograms.removeAll { $0.id == id }
        if openedProgramID == id {
            openedProgramID = nil
        }
    }

    /// 作業中のプログラムを全部消す
    func clear() {
        program = BlockProgram()
        openedProgramID = nil
    }

    private func normalized(_ name: String) -> String {
        let trimmed = name.trimmingCharacters(in: .whitespacesAndNewlines)
        return trimmed.isEmpty ? suggestedName : trimmed
    }

    private func showNotice(_ message: String, isError: Bool) {
        notice = Notice(message: message, isError: isError, count: notice.count + 1)
    }

    // MARK: 編集

    func append(_ kind: BlockKind) {
        edit { $0.insert(Block(kind: kind), at: .end) }
    }

    func duplicate(id: UUID) {
        edit { $0.duplicate(id: id) }
    }

    /// ドラッグで運ばれてきたものを置く。置けたらtrue
    func drop(_ payload: String, at point: InsertionPoint) -> Bool {
        dropTarget = nil
        // 実行中は並べ替えもできないようにする
        guard !runner.isRunning else {
            return false
        }
        switch DragPayload(payload) {
        case let .new(kind):
            return edit { $0.insert(Block(kind: kind), at: point) }
        case let .move(id):
            return edit { $0.move(id: id, to: point) }
        case nil:
            return false
        }
    }

    /// 編集を試し、「同時にやる」の中で動き・ライト・音が重なるなら取りやめる。反映できたらtrue
    @discardableResult
    private func edit(_ change: (inout BlockProgram) -> Void) -> Bool {
        guard !runner.isRunning else {
            return false
        }
        var candidate = program
        change(&candidate)
        // 以前のバージョンで作った重なりは残っていても編集できるよう、増える時だけ止める
        guard candidate.resourceConflictCount <= program.resourceConflictCount else {
            showNotice(R.string.localizeString.programmingTogetherLimit(), isError: true)
            return false
        }
        program = candidate
        return true
    }

    /// パレットへ落とされたブロックを消す
    func dropToTrash(_ payload: String) -> Bool {
        guard !runner.isRunning, case let .move(id) = DragPayload(payload) else {
            return false
        }
        program.remove(id: id)
        return true
    }

    func setTargeted(_ isTargeted: Bool, _ point: InsertionPoint) {
        if isTargeted, !runner.isRunning {
            dropTarget = point
        } else if dropTarget == point {
            dropTarget = nil
        }
    }
}

/// ドラッグで運ぶ文字列。新しいブロックは"new:パレットの番号"、並べたブロックは"move:ID"
enum DragPayload {
    case new(BlockKind)
    case move(UUID)

    init?(_ string: String) {
        if string.hasPrefix("new:"), let index = Int(string.dropFirst(4)), BlockKind.templates.indices.contains(index) {
            self = .new(BlockKind.templates[index])
        } else if string.hasPrefix("move:"), let id = UUID(uuidString: String(string.dropFirst(5))) {
            self = .move(id)
        } else {
            return nil
        }
    }

    static func new(index: Int) -> String { "new:\(index)" }
    static func move(_ id: UUID) -> String { "move:\(id.uuidString)" }
}

// MARK: - 画面

struct ProgrammingView: View {
    let model: ProgrammingModel
    var onBack: () -> Void = {}

    @State private var isConfirmingClear = false
    @State private var isSaving = false
    @State private var saveName = ""
    @State private var isShowingSavedPrograms = false

    var body: some View {
        RailScreen(top: .back(label: R.string.localizeString.commonBack(), action: onBack)) {
            RailButton(systemImage: "trash", label: R.string.localizeString.programmingClear()) {
                isConfirmingClear = true
            }
            .disabled(model.runner.isRunning || model.program.blocks.isEmpty)
            .opacity(model.runner.isRunning || model.program.blocks.isEmpty ? 0.4 : 1)
        } content: {
            VStack(alignment: .leading, spacing: 10) {
                header
                HStack(spacing: 10) {
                    BlockPalette(model: model)
                        .frame(width: BlockPalette.width)
                    ScriptArea(model: model)
                }
            }
            .padding(.top, 2)
        }
        // 横向きのiPhoneではconfirmationDialogがポップオーバーになりキャンセルが見えないので、alertで確かめる
        .alert(R.string.localizeString.programmingClearConfirm(), isPresented: $isConfirmingClear) {
            Button(R.string.localizeString.programmingClear(), role: .destructive) {
                model.clear()
            }
            Button(R.string.localizeString.programmingCancel(), role: .cancel) {}
        }
        .alert(R.string.localizeString.programmingSaveTitle(), isPresented: $isSaving) {
            TextField(R.string.localizeString.programmingSavePlaceholder(), text: $saveName)
            if model.openedProgram != nil {
                Button(R.string.localizeString.programmingSaveOverwrite()) { model.overwrite(name: saveName) }
                Button(R.string.localizeString.programmingSaveNew()) { model.saveAsNew(name: saveName) }
            } else {
                Button(R.string.localizeString.programmingSave()) { model.saveAsNew(name: saveName) }
            }
            Button(R.string.localizeString.programmingCancel(), role: .cancel) {}
        }
        .sheet(isPresented: $isShowingSavedPrograms) {
            SavedProgramsSheet(model: model)
        }
    }

    private var header: some View {
        HStack(spacing: 8) {
            RailTitle(text: R.string.localizeString.programmingTitle())
                .layoutPriority(1)
            if let name = model.openedProgram?.name {
                // 開いている保存したプログラムの名前
                Text(name)
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(Palette.secondaryInk)
                    .lineLimit(1)
                    .padding(.horizontal, 10)
                    .frame(height: 26)
                    .background(Palette.subtleBackground, in: Capsule())
            }
            Spacer(minLength: 8)
            HeaderButton(title: R.string.localizeString.programmingOpen(), systemImage: "folder") {
                isShowingSavedPrograms = true
            }
            .disabled(model.runner.isRunning)
            HeaderButton(title: R.string.localizeString.programmingSave(), systemImage: "square.and.arrow.down") {
                saveName = model.suggestedName
                isSaving = true
            }
            .disabled(model.runner.isRunning || model.program.blocks.isEmpty)
            RunButton(isRunning: model.runner.isRunning) {
                if model.runner.isRunning {
                    model.runner.stop()
                } else {
                    model.runner.start(model.program)
                }
            }
        }
    }
}

/// 開く・保存のボタン
private struct HeaderButton: View {
    let title: String
    let systemImage: String
    let onTap: () -> Void
    @Environment(\.isEnabled) private var isEnabled

    var body: some View {
        Button { onTap() } label: {
            Label(title, systemImage: systemImage)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(isEnabled ? Palette.ink : Palette.disabledInk)
                .padding(.horizontal, 14)
                .frame(height: 40)
                .background(isEnabled ? Palette.retry : Palette.disabled, in: Capsule())
                .lineLimit(1)
        }
        .buttonStyle(.plain)
    }
}

/// 保存したプログラムの一覧。タップで開き、スワイプで消す
private struct SavedProgramsSheet: View {
    let model: ProgrammingModel
    @Environment(\.dismiss) private var dismiss
    @State private var pendingOpen: SavedProgram?

    var body: some View {
        VStack(spacing: 0) {
            // アプリの他の画面に合わせ、ナビゲーションバーは使わずに見出しと閉じるボタンを置く
            HStack {
                RailTitle(text: R.string.localizeString.programmingSavedTitle())
                Spacer()
                Button { dismiss() } label: {
                    Text(R.string.localizeString.controllerDialogButtonText())
                        .font(.system(size: 14, weight: .heavy))
                        .foregroundStyle(Palette.ink)
                        .padding(.horizontal, 16)
                        .frame(height: 38)
                        .background(Palette.retry, in: Capsule())
                }
                .buttonStyle(.plain)
            }
            .padding(.horizontal, 20)
            .padding(.top, 16)
            .padding(.bottom, 4)
            Group {
                if model.savedPrograms.isEmpty {
                    ContentUnavailableView(R.string.localizeString.programmingSavedEmpty(), systemImage: "folder")
                } else {
                    List {
                        ForEach(model.sortedSavedPrograms) { saved in
                            Button {
                                // 保存していない変更が消えてしまう時は確かめる
                                if model.hasUnsavedChanges {
                                    pendingOpen = saved
                                } else {
                                    open(saved)
                                }
                            } label: {
                                row(saved)
                            }
                            .swipeActions {
                                Button(R.string.localizeString.programmingDelete(), systemImage: "trash", role: .destructive) {
                                    model.deleteSaved(id: saved.id)
                                }
                            }
                        }
                    }
                    .scrollContentBackground(.hidden)
                }
            }
            .frame(maxHeight: .infinity)
        }
        .background(Palette.subtleBackground)
        .alert(R.string.localizeString.programmingOpenConfirm(),
               isPresented: Binding(get: { pendingOpen != nil }, set: { if !$0 { pendingOpen = nil } }),
               presenting: pendingOpen) { saved in
            Button(R.string.localizeString.programmingOpen(), role: .destructive) { open(saved) }
            Button(R.string.localizeString.programmingCancel(), role: .cancel) {}
        }
    }

    private func row(_ saved: SavedProgram) -> some View {
        HStack(spacing: 12) {
            Image(systemName: "puzzlepiece.extension.fill")
                .font(.system(size: 16, weight: .bold))
                .foregroundStyle(.white)
                .frame(width: 34, height: 34)
                .background(Color(hex: 0x4C97FF), in: RoundedRectangle(cornerRadius: 10, style: .continuous))
            VStack(alignment: .leading, spacing: 3) {
                Text(saved.name)
                    .font(.system(size: 15, weight: .bold))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                Text("\(R.string.localizeString.programmingSavedBlocks(saved.program.blockCount)) · \(saved.updatedAt.formatted(date: .abbreviated, time: .shortened))")
                    .font(.system(size: 12))
                    .foregroundStyle(Palette.secondaryInk)
                    .lineLimit(1)
            }
            Spacer()
            if saved.id == model.openedProgramID {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundStyle(Palette.connected)
            }
        }
        .contentShape(Rectangle())
    }

    private func open(_ saved: SavedProgram) {
        model.open(saved)
        dismiss()
    }
}

private struct RunButton: View {
    let isRunning: Bool
    let onTap: () -> Void

    var body: some View {
        Button { onTap() } label: {
            Label(isRunning ? R.string.localizeString.programmingStop() : R.string.localizeString.programmingStart(),
                  systemImage: isRunning ? "stop.fill" : "play.fill")
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(isRunning ? Color.white : Palette.actionInk)
                .padding(.horizontal, 22)
                .frame(height: 40)
                .background(isRunning ? Color(hex: 0xE5484D) : Palette.action, in: Capsule())
                .contentTransition(.symbolEffect(.replace))
        }
        .buttonStyle(.plain)
    }
}

// MARK: - パレット

private struct BlockPalette: View {
    static let width: CGFloat = 260
    /// 見本のブロックを収める幅(カテゴリの列と余白を除く)
    static let blockWidth: CGFloat = width - 52 - 20

    let model: ProgrammingModel
    @State private var isTrashTargeted = false

    var body: some View {
        ScrollViewReader { proxy in
            HStack(spacing: 0) {
                VStack(spacing: 4) {
                    ForEach(BlockKind.Category.allCases, id: \.self) { category in
                        Button {
                            withAnimation { proxy.scrollTo(category, anchor: .top) }
                        } label: {
                            VStack(spacing: 2) {
                                Image(systemName: category.systemImage)
                                    .font(.system(size: 12, weight: .bold))
                                    .foregroundStyle(.white)
                                    .frame(width: 26, height: 26)
                                    .background(category.color, in: Circle())
                                Text(category.title)
                                    .font(.system(size: 9, weight: .bold))
                                    .foregroundStyle(Palette.secondaryInk)
                                    .lineLimit(1)
                                    .minimumScaleFactor(0.6)
                            }
                            .frame(width: 52, height: 48)
                            .contentShape(Rectangle())
                        }
                        .buttonStyle(.plain)
                    }
                    Spacer(minLength: 0)
                }
                .padding(.vertical, 6)
                .background(Palette.subtleBackground)

                ScrollView {
                    VStack(alignment: .leading, spacing: 8) {
                        ForEach(BlockKind.Category.allCases, id: \.self) { category in
                            Text(category.title)
                                .font(.system(size: 12, weight: .heavy))
                                .foregroundStyle(Palette.secondaryInk)
                                .padding(.top, 4)
                                .id(category)
                            ForEach(BlockKind.templates.indices.filter { BlockKind.templates[$0].category == category }, id: \.self) { index in
                                let kind = BlockKind.templates[index]
                                PaletteBlock(kind: kind)
                                    .shrinkToFit(width: Self.blockWidth)
                                    .contentShape(Rectangle())
                                    .onTapGesture { model.append(kind) }
                                    .draggable(DragPayload.new(index: index)) {
                                        PaletteBlock(kind: kind)
                                    }
                                    .accessibilityElement(children: .ignore)
                                    .accessibilityLabel(kind.accessibilityText)
                                    .accessibilityAddTraits(.isButton)
                            }
                        }
                    }
                    .padding(10)
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .scrollIndicators(.hidden)
            }
        }
        .background(Color.white)
        .clipShape(RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay {
            // 並べたブロックをここへ戻すと消える
            if isTrashTargeted {
                RoundedRectangle(cornerRadius: 16, style: .continuous)
                    .fill(Color.black.opacity(0.35))
                    .overlay(Image(systemName: "trash.fill").font(.system(size: 36, weight: .bold)).foregroundStyle(.white))
                    .allowsHitTesting(false)
            }
        }
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.border, lineWidth: 1))
        .dropDestination(for: String.self) { items, _ in
            items.first.map(model.dropToTrash) ?? false
        } isTargeted: { isTrashTargeted = $0 }
        .disabled(model.runner.isRunning)
        .opacity(model.runner.isRunning ? 0.5 : 1)
    }
}

/// 幅に収まらない時だけ縮めて表示する
private struct ShrinkToFit: ViewModifier {
    let width: CGFloat
    @State private var size = CGSize.zero

    func body(content: Content) -> some View {
        let scale = size.width > width ? width / size.width : 1
        content
            .fixedSize()
            .onGeometryChange(for: CGSize.self) { $0.size } action: { size = $0 }
            .scaleEffect(scale, anchor: .topLeading)
            .frame(width: size.width * scale, height: size.height * scale, alignment: .topLeading)
    }
}

private extension View {
    func shrinkToFit(width: CGFloat) -> some View {
        modifier(ShrinkToFit(width: width))
    }
}

// MARK: - プログラムを並べる場所

private struct ScriptArea: View {
    let model: ProgrammingModel
    @State private var isShowingNotice = false
    @State private var noticeTask: Task<Void, Never>?

    var body: some View {
        ScrollView([.vertical, .horizontal]) {
            VStack(alignment: .leading, spacing: 0) {
                HatBlock()
                    .zIndex(1)
                    .dropTarget(model: model, point: .start)
                BlockList(model: model, blocks: model.program.blocks)
                if model.program.blocks.isEmpty {
                    Text(R.string.localizeString.programmingEmpty())
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.secondaryInk)
                        .padding(.top, 16)
                        .frame(maxWidth: 280, alignment: .leading)
                        .fixedSize(horizontal: false, vertical: true)
                }
                // 下の空いた場所に落とすと最後に付ける
                Color.clear
                    .frame(width: 280, height: 120)
                    .contentShape(Rectangle())
                    .dropDestination(for: String.self) { items, _ in
                        items.first.map { model.drop($0, at: .end) } ?? false
                    } isTargeted: { model.setTargeted($0, .end) }
            }
            .padding(14)
            .frame(maxWidth: .infinity, alignment: .topLeading)
        }
        .scrollIndicators(.hidden)
        .overlay(alignment: .bottom) {
            if isShowingNotice {
                Label(model.notice.message, systemImage: model.notice.isError ? "exclamationmark.circle.fill" : "checkmark.circle.fill")
                    .font(.system(size: 13, weight: .bold))
                    .foregroundStyle(.white)
                    .padding(.horizontal, 14)
                    .padding(.vertical, 9)
                    .background(Palette.ink.opacity(0.88), in: Capsule())
                    .padding(12)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
                    .allowsHitTesting(false)
            }
        }
        // 保存した時や、「同時にやる」に動き・ライト・音を2つ入れようとして置けなかった時に知らせる
        .sensoryFeedback(trigger: model.notice.count) { _, _ in
            model.notice.isError ? .error : .success
        }
        .onChange(of: model.notice.count) {
            withAnimation(.spring(duration: 0.3)) { isShowingNotice = true }
            noticeTask?.cancel()
            noticeTask = Task {
                try? await Task.sleep(for: .seconds(2.5))
                guard !Task.isCancelled else { return }
                withAnimation(.easeOut(duration: 0.25)) { isShowingNotice = false }
            }
        }
        .background(Palette.subtleBackground, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous).stroke(Palette.border, lineWidth: 1))
    }
}

/// プログラムの始まりを表す帽子の形のブロック
private struct HatBlock: View {
    var body: some View {
        Label(R.string.localizeString.programmingHat(), systemImage: "play.fill")
            .font(.system(size: 14, weight: .heavy))
            .foregroundStyle(Color(hex: 0x4D3600))
            .padding(.leading, 12)
            .padding(.trailing, 16)
            .frame(height: BlockMetrics.height + 6)
            .fixedSize()
            .background(
                StackBlockShape(hasTopNotch: false)
                    .fill(Color(hex: 0xFFBF00))
                    .overlay(StackBlockShape(hasTopNotch: false).stroke(Color(hex: 0xCC9900), lineWidth: 1))
            )
    }
}

private struct BlockList: View {
    let model: ProgrammingModel
    let blocks: [Block]

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 下のブロックほど手前に置き、上のブロックの凸が下のブロックの凹みに収まって見えるようにする
            ForEach(Array(blocks.enumerated()), id: \.element.id) { index, block in
                ScriptBlock(model: model, block: block)
                    .zIndex(Double(blocks.count - index))
            }
        }
    }
}

/// 並べたブロック。C型なら中のブロックも並べる
private struct ScriptBlock: View {
    let model: ProgrammingModel
    let block: Block

    private var isActive: Bool { model.runner.activeBlockIDs.contains(block.id) }
    private var isEditable: Bool { !model.runner.isRunning }

    var body: some View {
        let category = block.kind.category
        Group {
            if block.kind.isContainer {
                VStack(alignment: .leading, spacing: 0) {
                    header
                        .dropTarget(model: model, point: .inside(block.id))
                    HStack(spacing: 0) {
                        Color.clear.frame(width: BlockMetrics.armWidth)
                        if block.children.isEmpty {
                            Color.clear.frame(width: 60, height: BlockMetrics.emptyInnerHeight)
                        } else {
                            AnyView(BlockList(model: model, blocks: block.children))
                        }
                    }
                    Color.clear
                        .frame(width: 60, height: BlockMetrics.footerHeight)
                        .dropTarget(model: model, point: .after(block.id))
                }
                .background(alignment: .topLeading) {
                    blockShape(ContainerBlockShape(headerHeight: BlockMetrics.height), category: category)
                }
            } else {
                header
                    .background(blockShape(StackBlockShape(), category: category))
                    .dropTarget(model: model, point: .after(block.id))
            }
        }
        .contextMenu {
            if isEditable {
                Button(R.string.localizeString.programmingDuplicate(), systemImage: "plus.square.on.square") {
                    model.duplicate(id: block.id)
                }
                Button(R.string.localizeString.programmingDelete(), systemImage: "trash", role: .destructive) {
                    model.program.remove(id: block.id)
                }
            }
        }
    }

    private var header: some View {
        BlockLabel(kind: block.kind, onChange: isEditable ? { model.program.update(id: block.id, kind: $0) } : nil)
            .padding(.leading, 10)
            .padding(.trailing, 12)
            .frame(height: BlockMetrics.height)
            .contentShape(Rectangle())
            .draggable(DragPayload.move(block.id)) {
                PaletteBlock(kind: block.kind)
            }
            .accessibilityElement(children: .contain)
            .accessibilityLabel(block.kind.accessibilityText)
    }

    private func blockShape<S: Shape>(_ shape: S, category: BlockKind.Category) -> some View {
        shape.fill(category.color)
            .overlay(shape.stroke(isActive ? Color(hex: 0xFFE14D) : category.edgeColor, lineWidth: isActive ? 4 : 1))
            .shadow(color: isActive ? Color(hex: 0xFFC800).opacity(0.8) : .clear, radius: 6)
    }
}

// MARK: - 落とす場所

private struct DropTargetModifier: ViewModifier {
    let model: ProgrammingModel
    let point: InsertionPoint

    func body(content: Content) -> some View {
        content
            .overlay(alignment: .bottomLeading) {
                if model.dropTarget == point {
                    // ここに入ることを示す線
                    Capsule()
                        .fill(Color.white)
                        .overlay(Capsule().stroke(Palette.rail, lineWidth: 2))
                        .frame(width: 120, height: 6)
                        .offset(x: point.isInside ? BlockMetrics.armWidth : 0, y: 3)
                        .allowsHitTesting(false)
                }
            }
            .dropDestination(for: String.self) { items, _ in
                items.first.map { model.drop($0, at: point) } ?? false
            } isTargeted: { model.setTargeted($0, point) }
    }
}

private extension View {
    func dropTarget(model: ProgrammingModel, point: InsertionPoint) -> some View {
        modifier(DropTargetModifier(model: model, point: point))
    }
}

private extension InsertionPoint {
    var isInside: Bool {
        if case .inside = self { return true }
        return false
    }
}

extension BlockKind {
    /// VoiceOverで読み上げる文
    var accessibilityText: String {
        segments.map { segment in
            switch segment {
            case let .text(text): return text
            case let .slot(name): return slot(name)?.label ?? ""
            }
        }
        .joined(separator: " ")
    }
}

// MARK: - Preview

#Preview(traits: .landscapeRight) {
    var program = BlockProgram()
    program.insert(Block(kind: .together, children: [
        Block(kind: .move(.forward, speed: 60, seconds: 1)),
        Block(kind: .note(.c, seconds: 1)),
        Block(kind: .light(.green)),
    ]), at: .end)
    program.insert(Block(kind: .forever, children: [
        Block(kind: .moveForever(.forward, speed: 60)),
        Block(kind: .ifEvent(.collision), children: [
            Block(kind: .move(.backward, speed: 60, seconds: 1)),
            Block(kind: .move(.turnRight, speed: 40, seconds: 0.5)),
        ]),
    ]), at: .end)
    return ProgrammingView(model: ProgrammingModel(storage: MemoryProgramStorage(workingProgram: program), runner: ProgramRunner(cube: MockCubeCommander())))
}

#Preview("もし", traits: .landscapeRight) {
    var program = BlockProgram()
    program.insert(Block(kind: .forever, children: [
        Block(kind: .moveForever(.forward, speed: 60)),
        Block(kind: .ifEvent(.collision), children: [
            Block(kind: .move(.backward, speed: 60, seconds: 1)),
            Block(kind: .light(.red)),
        ]),
    ]), at: .end)
    return ProgrammingView(model: ProgrammingModel(storage: MemoryProgramStorage(workingProgram: program), runner: ProgramRunner(cube: MockCubeCommander())))
}

#Preview("保存したプログラム", traits: .landscapeRight) {
    var square = BlockProgram()
    square.insert(Block(kind: .repeatCount(4), children: [
        Block(kind: .move(.forward, speed: 60, seconds: 1)),
        Block(kind: .move(.turnRight, speed: 40, seconds: 0.5)),
    ]), at: .end)
    var bump = BlockProgram()
    bump.insert(Block(kind: .forever, children: [Block(kind: .moveForever(.forward, speed: 60))]), at: .end)
    let saved = [
        SavedProgram(name: "四角く走る", program: square, updatedAt: Date().addingTimeInterval(-3600)),
        SavedProgram(name: "ぶつかったら下がる", program: bump, updatedAt: Date()),
    ]
    let model = ProgrammingModel(storage: MemoryProgramStorage(workingProgram: square, savedPrograms: saved, openedProgramID: saved[0].id),
                                 runner: ProgramRunner(cube: MockCubeCommander()))
    return SavedProgramsSheet(model: model)
}
