//
//  BlockProgram.swift
//  ToioController
//

import Foundation

// MARK: - ブロックの引数

enum MoveDirection: String, Codable, CaseIterable {
    case forward, backward, turnRight, turnLeft
}

enum LightColor: String, Codable, CaseIterable {
    case red, orange, yellow, green, cyan, blue, purple, white

    var rgb: (UInt8, UInt8, UInt8) {
        switch self {
        case .red: return (0xFF, 0x00, 0x00)
        case .orange: return (0xFF, 0x50, 0x00)
        case .yellow: return (0xFF, 0xC0, 0x00)
        case .green: return (0x00, 0xFF, 0x00)
        case .cyan: return (0x00, 0xC0, 0xFF)
        case .blue: return (0x00, 0x00, 0xFF)
        case .purple: return (0xA0, 0x00, 0xFF)
        case .white: return (0xFF, 0xFF, 0xFF)
        }
    }
}

/// ドから高いドまでの音階
enum ScaleNote: Int, Codable, CaseIterable {
    case c, d, e, f, g, a, b, highC

    /// MIDIノート番号(toioの仕様では57が440Hzのラ)
    var midiNote: UInt8 {
        switch self {
        case .c: return 48
        case .d: return 50
        case .e: return 52
        case .f: return 53
        case .g: return 55
        case .a: return 57
        case .b: return 59
        case .highC: return 60
        }
    }
}

/// 「〜まで待つ」で待てるcubeの出来事
enum CubeEvent: String, Codable, CaseIterable {
    case button, doubleTap, collision, shake
}

/// 選べる値の一覧
enum BlockOptions {
    static let seconds: [Double] = [0.5, 1, 1.5, 2, 3, 4, 5]
    static let noteSeconds: [Double] = [0.25, 0.5, 1, 2]
    static let speeds: [Int] = [20, 40, 60, 80, 100]
    static let repeatCounts: [Int] = [2, 3, 4, 5, 6, 8, 10, 20]
    /// 効果音ID(0〜10)。表示は1始まり
    static let sounds: [Int] = Array(0 ... 10)
}

// MARK: - ブロック

enum BlockKind: Codable, Equatable {
    /// 指定秒数動いて止まる
    case move(MoveDirection, speed: Int, seconds: Double)
    /// 動き始めて次のブロックに進む
    case moveForever(MoveDirection, speed: Int)
    /// すぐ止まって次へ進む(以前のバージョンで保存したプログラム用。パレットにはstopForを置く)
    case stop
    /// 止まって、指定秒数待ってから次へ進む
    case stopFor(seconds: Double)
    case light(LightColor)
    case lightOff
    case sound(Int)
    case note(ScaleNote, seconds: Double)
    case wait(seconds: Double)
    case waitUntil(CubeEvent)
    case repeatCount(Int)
    case forever
    /// 中のブロックを全部同時に始め、全部終わったら次へ進む
    case together
    /// 前回ここを通ってから出来事が起きていたら中を実行する
    case ifEvent(CubeEvent)

    enum Category: CaseIterable {
        case motion, light, sound, control, sensor
    }

    var category: Category {
        switch self {
        case .move, .moveForever, .stop, .stopFor: return .motion
        case .light, .lightOff: return .light
        case .sound, .note: return .sound
        case .wait, .repeatCount, .forever, .together: return .control
        case .waitUntil, .ifEvent: return .sensor
        }
    }

    /// 中にブロックを入れられる(C型の)ブロックか
    var isContainer: Bool {
        switch self {
        case .repeatCount, .forever, .together, .ifEvent: return true
        default: return false
        }
    }

    /// パレットに並べるブロック
    static let templates: [BlockKind] = [
        .move(.forward, speed: 60, seconds: 1),
        .move(.backward, speed: 60, seconds: 1),
        .move(.turnRight, speed: 40, seconds: 1),
        .move(.turnLeft, speed: 40, seconds: 1),
        .moveForever(.forward, speed: 60),
        .stopFor(seconds: 1),
        .light(.red),
        .light(.blue),
        .lightOff,
        .sound(0),
        .note(.c, seconds: 0.5),
        .wait(seconds: 1),
        .repeatCount(4),
        .forever,
        .together,
        .ifEvent(.collision),
        .waitUntil(.button),
        .waitUntil(.doubleTap),
        .waitUntil(.collision),
        .waitUntil(.shake),
    ]
}

struct Block: Identifiable, Codable, Equatable {
    var id = UUID()
    var kind: BlockKind
    var children: [Block] = []

    /// IDを振り直したコピー(複製用)
    func copied() -> Block {
        Block(kind: kind, children: children.map { $0.copied() })
    }
}

// MARK: - プログラム

/// ブロックを差し込む位置
enum InsertionPoint: Equatable {
    /// 一番上の並びの先頭
    case start
    /// 一番上の並びの最後
    case end
    /// 指定したブロックのすぐ後ろ
    case after(UUID)
    /// 指定したC型ブロックの中の先頭
    case inside(UUID)
}

struct BlockProgram: Codable, Equatable {
    var blocks: [Block] = []

    func block(id: UUID) -> Block? {
        Self.find(id, in: blocks)
    }

    mutating func insert(_ block: Block, at point: InsertionPoint) {
        switch point {
        case .start:
            blocks.insert(block, at: 0)
        case .end:
            blocks.append(block)
        case let .after(id):
            if !Self.insert(block, after: id, in: &blocks) {
                blocks.append(block)
            }
        case let .inside(id):
            if !Self.insert(block, inside: id, in: &blocks) {
                blocks.append(block)
            }
        }
    }

    @discardableResult
    mutating func remove(id: UUID) -> Block? {
        Self.remove(id, from: &blocks)
    }

    /// ブロックを別の位置へ移す。自分自身や自分の中へは移せない
    mutating func move(id: UUID, to point: InsertionPoint) {
        guard let block = block(id: id) else {
            return
        }
        switch point {
        case .start, .end:
            break
        case let .after(target), let .inside(target):
            if target == id || Self.find(target, in: block.children) != nil {
                return
            }
        }
        remove(id: id)
        insert(block, at: point)
    }

    mutating func update(id: UUID, kind: BlockKind) {
        Self.modify(id, in: &blocks) { $0.kind = kind }
    }

    mutating func duplicate(id: UUID) {
        guard let block = block(id: id) else {
            return
        }
        insert(block.copied(), at: .after(id))
    }

    // MARK: - 木の操作

    private static func find(_ id: UUID, in blocks: [Block]) -> Block? {
        for block in blocks {
            if block.id == id {
                return block
            }
            if let found = find(id, in: block.children) {
                return found
            }
        }
        return nil
    }

    private static func insert(_ newBlock: Block, after id: UUID, in blocks: inout [Block]) -> Bool {
        if let index = blocks.firstIndex(where: { $0.id == id }) {
            blocks.insert(newBlock, at: index + 1)
            return true
        }
        for index in blocks.indices where insert(newBlock, after: id, in: &blocks[index].children) {
            return true
        }
        return false
    }

    private static func insert(_ newBlock: Block, inside id: UUID, in blocks: inout [Block]) -> Bool {
        for index in blocks.indices {
            if blocks[index].id == id {
                blocks[index].children.insert(newBlock, at: 0)
                return true
            }
            if insert(newBlock, inside: id, in: &blocks[index].children) {
                return true
            }
        }
        return false
    }

    private static func remove(_ id: UUID, from blocks: inout [Block]) -> Block? {
        if let index = blocks.firstIndex(where: { $0.id == id }) {
            return blocks.remove(at: index)
        }
        for index in blocks.indices {
            if let removed = remove(id, from: &blocks[index].children) {
                return removed
            }
        }
        return nil
    }

    private static func modify(_ id: UUID, in blocks: inout [Block], _ change: (inout Block) -> Void) {
        for index in blocks.indices {
            if blocks[index].id == id {
                change(&blocks[index])
                return
            }
            modify(id, in: &blocks[index].children, change)
        }
    }
}

// MARK: - 「同時にやる」の決まり

/// cubeに1つずつしかないもの。「同時にやる」の中で同時に使えるのはそれぞれ1つまで
enum CubeResource: CaseIterable {
    /// 左右のモーター(動き)
    case motor
    /// ランプ(ライト)
    case lamp
    /// スピーカー(音)
    case speaker
}

extension BlockKind.Category {
    var resource: CubeResource? {
        switch self {
        case .motion: return .motor
        case .light: return .lamp
        case .sound: return .speaker
        case .control, .sensor: return nil
        }
    }
}

extension Block {
    /// 自分か中のブロックがresourceを使うか
    func uses(_ resource: CubeResource) -> Bool {
        kind.category.resource == resource || children.contains { $0.uses(resource) }
    }
}

extension BlockProgram {
    /// 「同時にやる」の中で、同じもの(動き・ライト・音)を使う並びが重なっている数
    var resourceConflictCount: Int {
        Self.resourceConflictCount(in: blocks)
    }

    private static func resourceConflictCount(in blocks: [Block]) -> Int {
        blocks.reduce(0) { count, block in
            var extra = 0
            if block.kind == .together {
                for resource in CubeResource.allCases {
                    extra += max(0, block.children.filter { $0.uses(resource) }.count - 1)
                }
            }
            return count + extra + resourceConflictCount(in: block.children)
        }
    }
}
