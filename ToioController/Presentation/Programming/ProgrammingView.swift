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
        didSet { onChange(program) }
    }

    let runner: ProgramRunner
    /// ドラッグ中のブロックを落とすと入る位置(差し込み線を出す)
    var dropTarget: InsertionPoint?

    @ObservationIgnored private let onChange: (BlockProgram) -> Void

    init(program: BlockProgram, runner: ProgramRunner, onChange: @escaping (BlockProgram) -> Void = { _ in }) {
        self.program = program
        self.runner = runner
        self.onChange = onChange
    }

    func append(_ kind: BlockKind) {
        program.insert(Block(kind: kind), at: .end)
    }

    /// ドラッグで運ばれてきたものを置く。置けたらtrue
    func drop(_ payload: String, at point: InsertionPoint) -> Bool {
        dropTarget = nil
        switch DragPayload(payload) {
        case let .new(kind):
            program.insert(Block(kind: kind), at: point)
            return true
        case let .move(id):
            program.move(id: id, to: point)
            return true
        case nil:
            return false
        }
    }

    /// パレットへ落とされたブロックを消す
    func dropToTrash(_ payload: String) -> Bool {
        guard case let .move(id) = DragPayload(payload) else {
            return false
        }
        program.remove(id: id)
        return true
    }

    func setTargeted(_ isTargeted: Bool, _ point: InsertionPoint) {
        if isTargeted {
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
        .confirmationDialog(R.string.localizeString.programmingClearConfirm(), isPresented: $isConfirmingClear, titleVisibility: .visible) {
            Button(R.string.localizeString.programmingClear(), role: .destructive) {
                model.program = BlockProgram()
            }
            Button(R.string.localizeString.programmingCancel(), role: .cancel) {}
        }
    }

    private var header: some View {
        HStack {
            RailTitle(text: R.string.localizeString.programmingTitle())
            Spacer()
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
                    model.program.duplicate(id: block.id)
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
    return ProgrammingView(model: ProgrammingModel(program: program, runner: ProgramRunner(cube: MockCubeCommander())))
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
    return ProgrammingView(model: ProgrammingModel(program: program, runner: ProgramRunner(cube: MockCubeCommander())))
}
