//
//  UserStore.swift
//  ToioController
//
//  Created by 佐川 晴海 on 2020/05/29.
//  Copyright © 2020 佐川晴海. All rights reserved.
//

import Foundation

enum UserStore {
    private enum Key: String {
        case appReview
        case up
        case down
        case left
        case right
        case blockProgram
        case savedPrograms
        case openedProgramID
    }

    /// 名前を付けて保存したプログラム
    static var savedPrograms: [SavedProgram] {
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: Key.savedPrograms.rawValue)
            }
        }
        get {
            guard let data = UserDefaults.standard.data(forKey: Key.savedPrograms.rawValue),
                  let programs = try? JSONDecoder().decode([SavedProgram].self, from: data) else {
                return []
            }
            return programs
        }
    }

    /// 作業中のプログラムをどの保存したプログラムから開いたか
    static var openedProgramID: UUID? {
        set {
            UserDefaults.standard.set(newValue?.uuidString, forKey: Key.openedProgramID.rawValue)
        }
        get {
            UserDefaults.standard.string(forKey: Key.openedProgramID.rawValue).flatMap(UUID.init(uuidString:))
        }
    }

    /// プログラミング画面で作ったプログラム
    static var blockProgram: BlockProgram {
        set {
            if let data = try? JSONEncoder().encode(newValue) {
                UserDefaults.standard.set(data, forKey: Key.blockProgram.rawValue)
            }
        }
        get {
            guard let data = UserDefaults.standard.data(forKey: Key.blockProgram.rawValue),
                  let program = try? JSONDecoder().decode(BlockProgram.self, from: data) else {
                return BlockProgram()
            }
            return program
        }
    }

    /// アプリのレビューが表示されたかどうか（一度表示されたユーザには再度表示は行わない）
    static var appReview: Bool {
        set {
            UserDefaults.standard.set(newValue, forKey: Key.appReview.rawValue)
            UserDefaults.standard.synchronize()
        }
        get {
            return UserDefaults.standard.bool(forKey: Key.appReview.rawValue)
        }
    }

    /// toioの操作スピード
    static var up: Int {
        set {
            UserDefaults.standard.set(newValue, forKey: Key.up.rawValue)
            UserDefaults.standard.synchronize()
        }
        get {
            if UserDefaults.standard.object(forKey: Key.up.rawValue) != nil {
                return UserDefaults.standard.integer(forKey: Key.up.rawValue)
            } else {
                return 60
            }
        }
    }

    static var down: Int {
        set {
            UserDefaults.standard.set(newValue, forKey: Key.down.rawValue)
            UserDefaults.standard.synchronize()
        }
        get {
            if UserDefaults.standard.object(forKey: Key.down.rawValue) != nil {
                return UserDefaults.standard.integer(forKey: Key.down.rawValue)
            } else {
                return 60
            }
        }
    }

    static var left: Int {
        set {
            UserDefaults.standard.set(newValue, forKey: Key.left.rawValue)
            UserDefaults.standard.synchronize()
        }
        get {
            if UserDefaults.standard.object(forKey: Key.left.rawValue) != nil {
                return UserDefaults.standard.integer(forKey: Key.left.rawValue)
            } else {
                return 60
            }
        }
    }

    static var right: Int {
        set {
            UserDefaults.standard.set(newValue, forKey: Key.right.rawValue)
            UserDefaults.standard.synchronize()
        }
        get {
            if UserDefaults.standard.object(forKey: Key.right.rawValue) != nil {
                return UserDefaults.standard.integer(forKey: Key.right.rawValue)
            } else {
                return 60
            }
        }
    }
}
