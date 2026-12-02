//
//  ProgramStorage.swift
//  ToioController
//

import Foundation

/// 名前を付けて保存したプログラム
struct SavedProgram: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var program: BlockProgram
    var updatedAt: Date
}

/// プログラムの保存先
protocol ProgramStorage: AnyObject {
    /// 作業中のプログラム(画面を閉じても残る)
    var workingProgram: BlockProgram { get set }
    var savedPrograms: [SavedProgram] { get set }
    /// 作業中のプログラムをどの保存したプログラムから開いたか
    var openedProgramID: UUID? { get set }
}

/// 端末に保存する
final class UserDefaultsProgramStorage: ProgramStorage {
    var workingProgram: BlockProgram {
        get { UserStore.blockProgram }
        set { UserStore.blockProgram = newValue }
    }

    var savedPrograms: [SavedProgram] {
        get { UserStore.savedPrograms }
        set { UserStore.savedPrograms = newValue }
    }

    var openedProgramID: UUID? {
        get { UserStore.openedProgramID }
        set { UserStore.openedProgramID = newValue }
    }
}

/// メモリにだけ持つ(Preview用)
final class MemoryProgramStorage: ProgramStorage {
    var workingProgram: BlockProgram
    var savedPrograms: [SavedProgram]
    var openedProgramID: UUID?

    init(workingProgram: BlockProgram = BlockProgram(), savedPrograms: [SavedProgram] = [], openedProgramID: UUID? = nil) {
        self.workingProgram = workingProgram
        self.savedPrograms = savedPrograms
        self.openedProgramID = openedProgramID
    }
}

extension BlockProgram {
    /// 中に入れたものも含めたブロックの数
    var blockCount: Int {
        Self.count(blocks)
    }

    private static func count(_ blocks: [Block]) -> Int {
        blocks.reduce(0) { $0 + 1 + count($1.children) }
    }
}
