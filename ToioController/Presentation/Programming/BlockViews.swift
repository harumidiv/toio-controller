//
//  BlockViews.swift
//  ToioController
//

import SwiftUI

// MARK: - 見た目の定数

enum BlockMetrics {
    static let height: CGFloat = 40
    /// 上の凹みと下の凸の位置・大きさ
    static let notchX: CGFloat = 12
    static let notchWidth: CGFloat = 18
    static let notchDepth: CGFloat = 5
    /// C型ブロックの左側の腕の幅と下の帯の高さ
    static let armWidth: CGFloat = 14
    static let footerHeight: CGFloat = 18
    /// 中が空のC型ブロックのすき間
    static let emptyInnerHeight: CGFloat = 24
}

extension BlockKind.Category {
    var color: Color {
        switch self {
        case .motion: return Color(hex: 0x4C97FF)
        case .light: return Color(hex: 0x9966FF)
        case .sound: return Color(hex: 0xCF63CF)
        case .control: return Color(hex: 0xFFAB19)
        case .sensor: return Color(hex: 0x2FA8C9)
        }
    }

    /// 縁取りと選択肢の文字の色
    var edgeColor: Color {
        switch self {
        case .motion: return Color(hex: 0x3373CC)
        case .light: return Color(hex: 0x774DCB)
        case .sound: return Color(hex: 0xBD42BD)
        case .control: return Color(hex: 0xCF8B17)
        case .sensor: return Color(hex: 0x1F86A3)
        }
    }

    var title: String {
        switch self {
        case .motion: return R.string.localizeString.programmingCategoryMotion()
        case .light: return R.string.localizeString.programmingCategoryLight()
        case .sound: return R.string.localizeString.programmingCategorySound()
        case .control: return R.string.localizeString.programmingCategoryControl()
        case .sensor: return R.string.localizeString.programmingCategorySensor()
        }
    }

    var systemImage: String {
        switch self {
        case .motion: return "arrow.up.and.down.and.arrow.left.and.right"
        case .light: return "lightbulb.fill"
        case .sound: return "music.note"
        case .control: return "repeat"
        case .sensor: return "hand.tap.fill"
        }
    }
}

// MARK: - 形

/// 角を丸めた多角形を描く。各頂点ごとに丸めの半径を指定する
private func roundedPolygon(_ points: [(CGPoint, CGFloat)]) -> Path {
    var path = Path()
    guard let first = points.first, let last = points.last else {
        return path
    }
    path.move(to: CGPoint(x: (first.0.x + last.0.x) / 2, y: (first.0.y + last.0.y) / 2))
    for index in points.indices {
        let next = points[(index + 1) % points.count].0
        path.addArc(tangent1End: points[index].0, tangent2End: next, radius: points[index].1)
    }
    path.closeSubpath()
    return path
}

/// 上の辺の凹み(左から右へ)
private func notch(atX x: CGFloat, y: CGFloat) -> [(CGPoint, CGFloat)] {
    let m = BlockMetrics.self
    return [(CGPoint(x: x, y: y), 2),
            (CGPoint(x: x + 4, y: y + m.notchDepth), 2),
            (CGPoint(x: x + m.notchWidth - 4, y: y + m.notchDepth), 2),
            (CGPoint(x: x + m.notchWidth, y: y), 2)]
}

/// notchを右から左へたどる版
private func reversedNotch(atX x: CGFloat, y: CGFloat) -> [(CGPoint, CGFloat)] {
    notch(atX: x, y: y).reversed()
}

/// 普通のブロック。上に凹み、下に凸(フレームの外へはみ出す)がある
struct StackBlockShape: Shape {
    var hasTopNotch = true

    func path(in rect: CGRect) -> Path {
        let w = rect.width, h = rect.height, x = BlockMetrics.notchX, r: CGFloat = 5
        var points: [(CGPoint, CGFloat)] = [(CGPoint(x: 0, y: 0), hasTopNotch ? r : 14)]
        if hasTopNotch {
            points += notch(atX: x, y: 0)
        }
        points += [(CGPoint(x: w, y: 0), hasTopNotch ? r : 14), (CGPoint(x: w, y: h), r)]
        points += reversedNotch(atX: x, y: h)
        points += [(CGPoint(x: 0, y: h), r)]
        return roundedPolygon(points).offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

/// くりかえしのC型ブロック
struct ContainerBlockShape: Shape {
    let headerHeight: CGFloat

    func path(in rect: CGRect) -> Path {
        let m = BlockMetrics.self
        let w = rect.width, h = rect.height, x = m.notchX, a = m.armWidth, r: CGFloat = 5
        let innerBottom = h - m.footerHeight
        var points: [(CGPoint, CGFloat)] = [(CGPoint(x: 0, y: 0), r)]
        points += notch(atX: x, y: 0)
        points += [(CGPoint(x: w, y: 0), r), (CGPoint(x: w, y: headerHeight), r)]
        points += reversedNotch(atX: a + x, y: headerHeight)
        points += [(CGPoint(x: a, y: headerHeight), r), (CGPoint(x: a, y: innerBottom), r)]
        points += notch(atX: a + x, y: innerBottom)
        points += [(CGPoint(x: w, y: innerBottom), r), (CGPoint(x: w, y: h), r)]
        points += reversedNotch(atX: x, y: h)
        points += [(CGPoint(x: 0, y: h), r)]
        return roundedPolygon(points).offsetBy(dx: rect.minX, dy: rect.minY)
    }
}

// MARK: - 文言

/// ブロックの文言を文字と選択肢の枠に分けたもの
enum BlockSegment: Hashable {
    case text(String)
    case slot(String)

    /// "{dir} {sec}秒" のような文言を分ける
    static func parse(_ template: String) -> [BlockSegment] {
        var segments = [BlockSegment]()
        var rest = Substring(template)
        while let open = rest.firstIndex(of: "{"), let close = rest[open...].firstIndex(of: "}") {
            let text = rest[..<open].trimmingCharacters(in: .whitespaces)
            if !text.isEmpty {
                segments.append(.text(text))
            }
            segments.append(.slot(String(rest[rest.index(after: open) ..< close])))
            rest = rest[rest.index(after: close)...]
        }
        let text = rest.trimmingCharacters(in: .whitespaces)
        if !text.isEmpty {
            segments.append(.text(text))
        }
        return segments
    }
}

/// 選択肢の1つ。選ぶとブロックがkindに変わる
struct SlotChoice {
    let label: String
    let kind: BlockKind
}

extension BlockKind {
    var template: String {
        switch self {
        case .move: return R.string.localizeString.programmingBlockMove()
        case .moveForever: return R.string.localizeString.programmingBlockMoveForever()
        case .stop: return R.string.localizeString.programmingBlockStop()
        case .stopFor: return R.string.localizeString.programmingBlockStopFor()
        case .light: return R.string.localizeString.programmingBlockLight()
        case .lightOff: return R.string.localizeString.programmingBlockLightOff()
        case .sound: return R.string.localizeString.programmingBlockSound()
        case .note: return R.string.localizeString.programmingBlockNote()
        case .wait: return R.string.localizeString.programmingBlockWait()
        case .waitUntil: return R.string.localizeString.programmingBlockWaitUntil()
        case .repeatCount: return R.string.localizeString.programmingBlockRepeat()
        case .forever: return R.string.localizeString.programmingBlockForever()
        case .together: return R.string.localizeString.programmingBlockTogether()
        case .ifEvent: return R.string.localizeString.programmingBlockIf()
        }
    }

    var segments: [BlockSegment] {
        BlockSegment.parse(template)
    }

    /// 枠に表示する値と、選べる値の一覧
    func slot(_ name: String) -> (label: String, choices: [SlotChoice])? {
        switch (self, name) {
        case let (.move(direction, speed, seconds), "dir"):
            return (direction.label, MoveDirection.allCases.map { SlotChoice(label: $0.label, kind: .move($0, speed: speed, seconds: seconds)) })
        case let (.move(direction, speed, seconds), "speed"):
            return ("\(speed)", BlockOptions.speeds.map { SlotChoice(label: "\($0)", kind: .move(direction, speed: $0, seconds: seconds)) })
        case let (.move(direction, speed, seconds), "sec"):
            return (Self.format(seconds), BlockOptions.seconds.map { SlotChoice(label: Self.format($0), kind: .move(direction, speed: speed, seconds: $0)) })
        case let (.moveForever(direction, speed), "dir"):
            return (direction.label, MoveDirection.allCases.map { SlotChoice(label: $0.label, kind: .moveForever($0, speed: speed)) })
        case let (.moveForever(direction, speed), "speed"):
            return ("\(speed)", BlockOptions.speeds.map { SlotChoice(label: "\($0)", kind: .moveForever(direction, speed: $0)) })
        case let (.light(color), "color"):
            return (color.label, LightColor.allCases.map { SlotChoice(label: $0.label, kind: .light($0)) })
        case let (.sound(id), "sound"):
            return ("\(id + 1)", BlockOptions.sounds.map { SlotChoice(label: "\($0 + 1)", kind: .sound($0)) })
        case let (.note(note, seconds), "note"):
            return (note.label, ScaleNote.allCases.map { SlotChoice(label: $0.label, kind: .note($0, seconds: seconds)) })
        case let (.note(note, seconds), "sec"):
            return (Self.format(seconds), BlockOptions.noteSeconds.map { SlotChoice(label: Self.format($0), kind: .note(note, seconds: $0)) })
        case let (.stopFor(seconds), "sec"):
            return (Self.format(seconds), BlockOptions.seconds.map { SlotChoice(label: Self.format($0), kind: .stopFor(seconds: $0)) })
        case let (.wait(seconds), "sec"):
            return (Self.format(seconds), BlockOptions.seconds.map { SlotChoice(label: Self.format($0), kind: .wait(seconds: $0)) })
        case let (.waitUntil(event), "event"):
            return (event.label, CubeEvent.allCases.map { SlotChoice(label: $0.label, kind: .waitUntil($0)) })
        case let (.ifEvent(event), "event"):
            return (event.conditionLabel, CubeEvent.allCases.map { SlotChoice(label: $0.conditionLabel, kind: .ifEvent($0)) })
        case let (.repeatCount(count), "count"):
            return ("\(count)", BlockOptions.repeatCounts.map { SlotChoice(label: "\($0)", kind: .repeatCount($0)) })
        default:
            return nil
        }
    }

    private static func format(_ seconds: Double) -> String {
        seconds.formatted(.number.precision(.fractionLength(0 ... 2)))
    }
}

extension MoveDirection {
    var label: String {
        switch self {
        case .forward: return R.string.localizeString.programmingDirectionForward()
        case .backward: return R.string.localizeString.programmingDirectionBackward()
        case .turnRight: return R.string.localizeString.programmingDirectionTurnRight()
        case .turnLeft: return R.string.localizeString.programmingDirectionTurnLeft()
        }
    }
}

extension LightColor {
    var label: String {
        switch self {
        case .red: return R.string.localizeString.programmingColorRed()
        case .orange: return R.string.localizeString.programmingColorOrange()
        case .yellow: return R.string.localizeString.programmingColorYellow()
        case .green: return R.string.localizeString.programmingColorGreen()
        case .cyan: return R.string.localizeString.programmingColorCyan()
        case .blue: return R.string.localizeString.programmingColorBlue()
        case .purple: return R.string.localizeString.programmingColorPurple()
        case .white: return R.string.localizeString.programmingColorWhite()
        }
    }

    var swatch: Color {
        let (r, g, b) = rgb
        return Color(hex: UInt32(r) << 16 | UInt32(g) << 8 | UInt32(b))
    }
}

extension ScaleNote {
    var label: String {
        let names = R.string.localizeString.programmingNotes().split(separator: ",").map { $0.trimmingCharacters(in: .whitespaces) }
        return names.indices.contains(rawValue) ? names[rawValue] : "\(midiNote)"
    }
}

extension CubeEvent {
    var label: String {
        switch self {
        case .button: return R.string.localizeString.programmingEventButton()
        case .doubleTap: return R.string.localizeString.programmingEventDoubleTap()
        case .collision: return R.string.localizeString.programmingEventCollision()
        case .shake: return R.string.localizeString.programmingEventShake()
        }
    }

    /// 「もし〜」に入れる言い方
    var conditionLabel: String {
        switch self {
        case .button: return R.string.localizeString.programmingIfEventButton()
        case .doubleTap: return R.string.localizeString.programmingIfEventDoubleTap()
        case .collision: return R.string.localizeString.programmingIfEventCollision()
        case .shake: return R.string.localizeString.programmingIfEventShake()
        }
    }
}

// MARK: - ブロックの中身

/// ブロックの文言と選択肢の枠。onChangeがnilなら選択肢は押せない(パレット用)
struct BlockLabel: View {
    let kind: BlockKind
    var onChange: ((BlockKind) -> Void)?
    /// パレット用の小さい表示
    var isCompact = false

    var body: some View {
        HStack(spacing: isCompact ? 4 : 6) {
            ForEach(Array(kind.segments.enumerated()), id: \.offset) { _, segment in
                switch segment {
                case let .text(text):
                    Text(text)
                        .font(.system(size: isCompact ? 12 : 14, weight: .bold))
                        .foregroundStyle(.white)
                        .fixedSize()
                case let .slot(name):
                    if let slot = kind.slot(name) {
                        SlotView(name: name, kind: kind, label: slot.label, choices: slot.choices, onChange: onChange, isCompact: isCompact)
                    }
                }
            }
        }
        .lineLimit(1)
    }
}

private struct SlotView: View {
    let name: String
    let kind: BlockKind
    let label: String
    let choices: [SlotChoice]
    let onChange: ((BlockKind) -> Void)?
    let isCompact: Bool

    var body: some View {
        if let onChange {
            Menu {
                ForEach(Array(choices.enumerated()), id: \.offset) { _, choice in
                    Button(choice.label) { onChange(choice.kind) }
                }
            } label: {
                capsule(showsChevron: true)
            }
            .menuStyle(.button)
            .buttonStyle(.plain)
        } else {
            capsule(showsChevron: false)
        }
    }

    private func capsule(showsChevron: Bool) -> some View {
        HStack(spacing: 3) {
            if name == "color", case let .light(color) = kind {
                Circle().fill(color.swatch)
                    .frame(width: 11, height: 11)
                    .overlay(Circle().stroke(Color.black.opacity(0.15), lineWidth: 1))
            }
            Text(label)
                .font(.system(size: isCompact ? 11 : 13, weight: .heavy))
                .fixedSize()
            if showsChevron {
                Image(systemName: "chevron.down")
                    .font(.system(size: 8, weight: .black))
            }
        }
        .foregroundStyle(kind.category.edgeColor)
        .padding(.horizontal, isCompact ? 6 : 9)
        .frame(height: isCompact ? 22 : 26)
        .background(Color.white, in: Capsule())
        .contentShape(Capsule())
    }
}

/// パレットに置く見本のブロック(中身を入れないC型は空の形で描く)
struct PaletteBlock: View {
    let kind: BlockKind

    var body: some View {
        let category = kind.category
        Group {
            if kind.isContainer {
                VStack(alignment: .leading, spacing: 0) {
                    header
                    Color.clear.frame(height: BlockMetrics.emptyInnerHeight * 0.6)
                    Color.clear.frame(height: BlockMetrics.footerHeight)
                }
                .background(alignment: .topLeading) {
                    shape(ContainerBlockShape(headerHeight: BlockMetrics.height), category: category)
                }
            } else {
                header
                    .background(shape(StackBlockShape(), category: category))
            }
        }
        .padding(.bottom, BlockMetrics.notchDepth)
    }

    private var header: some View {
        BlockLabel(kind: kind, isCompact: true)
            .padding(.leading, 8)
            .padding(.trailing, 10)
            .frame(height: BlockMetrics.height)
    }

    private func shape<S: Shape>(_ shape: S, category: BlockKind.Category) -> some View {
        shape.fill(category.color).overlay(shape.stroke(category.edgeColor, lineWidth: 1))
    }
}
