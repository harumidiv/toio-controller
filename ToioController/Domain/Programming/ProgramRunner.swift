//
//  ProgramRunner.swift
//  ToioController
//

import CoreBluetooth
import Foundation

// MARK: - cubeへの命令

/// プログラムの実行に必要なcubeの操作
@MainActor
protocol CubeCommanding: AnyObject {
    /// 左右のモーターを回す。速度は-115〜115(マイナスで後ろ向き)
    func setMotor(left: Int, right: Int)
    func stopMotor()
    func setLight(_ color: LightColor)
    func lightOff()
    func playSoundEffect(_ id: Int)
    func playNote(_ note: ScaleNote, seconds: Double)
    func stopSound()
    /// 呼んだ後に起きた出来事の回数
    func eventCount(_ event: CubeEvent) -> Int
}

/// toio Core Cubeの通信仕様に沿って書き込む
@MainActor
final class CubeCommander: CubeCommanding {
    private let cube: Cube
    private var counts = [CubeEvent: Int]()
    private var lastMotion = CubeMotion()

    init(cube: Cube) {
        self.cube = cube
        cube.onMotion = { [weak self] motion in
            self?.receive(motion)
        }
        cube.onButton = { [weak self] isPressed in
            if isPressed {
                self?.counts[.button, default: 0] += 1
            }
        }
        cube.enableEventNotifications()
    }

    func setMotor(left: Int, right: Int) {
        // [0x01, 左モーター(0x01), 向き, 速度, 右モーター(0x02), 向き, 速度]。向きは0x01で前、0x02で後ろ
        let bytes: [UInt8] = [0x01,
                              0x01, left >= 0 ? 0x01 : 0x02, UInt8(min(abs(left), 115)),
                              0x02, right >= 0 ? 0x01 : 0x02, UInt8(min(abs(right), 115))]
        cube.writeValue(characteristic: .moter, data: Data(bytes), type: .withoutResponse)
    }

    func stopMotor() {
        cube.writeValue(characteristic: .moter, data: Constant.WriteData.moterStop, type: .withoutResponse)
    }

    func setLight(_ color: LightColor) {
        // [0x03, 時間(0で消すまで), ランプ数, ランプID, R, G, B]
        let (r, g, b) = color.rgb
        cube.writeValue(characteristic: .light, data: Data([0x03, 0x00, 0x01, 0x01, r, g, b]), type: .withResponse)
    }

    func lightOff() {
        cube.writeValue(characteristic: .light, data: Data([0x01]), type: .withResponse)
    }

    func playSoundEffect(_ id: Int) {
        // [0x02, 効果音ID(0〜10), 音量]
        cube.writeValue(characteristic: .sound, data: Data([0x02, UInt8(clamping: id), 0xFF]), type: .withResponse)
    }

    func playNote(_ note: ScaleNote, seconds: Double) {
        // [0x03, 繰り返し回数, 操作数, 時間(10ms単位), MIDIノート番号, 音量]
        let duration = UInt8(clamping: Int((seconds * 100).rounded()))
        cube.writeValue(characteristic: .sound, data: Data([0x03, 0x01, 0x01, duration, note.midiNote, 0xFF]), type: .withResponse)
    }

    func stopSound() {
        cube.writeValue(characteristic: .sound, data: Data([0x01]), type: .withResponse)
    }

    func eventCount(_ event: CubeEvent) -> Int {
        counts[event, default: 0]
    }

    private func receive(_ motion: CubeMotion) {
        // 検出の値が変わった時に通知が届くので、0から変わった時を1回と数える
        if motion.collision, !lastMotion.collision {
            counts[.collision, default: 0] += 1
        }
        if motion.doubleTap, !lastMotion.doubleTap {
            counts[.doubleTap, default: 0] += 1
        }
        if motion.shake > 0, lastMotion.shake == 0 {
            counts[.shake, default: 0] += 1
        }
        lastMotion = motion
    }
}

/// cubeが無い時(Mockビルド)の動作確認用。センサーの出来事は一定の間隔で起きたことにする
@MainActor
final class MockCubeCommander: CubeCommanding {
    private let startDate = Date()

    func setMotor(left: Int, right: Int) { log("motor \(left) \(right)") }
    func stopMotor() { log("motor stop") }
    func setLight(_ color: LightColor) { log("light \(color)") }
    func lightOff() { log("light off") }
    func playSoundEffect(_ id: Int) { log("sound \(id)") }
    func playNote(_ note: ScaleNote, seconds: Double) { log("note \(note) \(seconds)") }
    func stopSound() { log("sound stop") }

    func eventCount(_ event: CubeEvent) -> Int {
        // 3秒ごとに1回起きたことにする
        Int(Date().timeIntervalSince(startDate) / 3)
    }

    private func log(_ message: String) {
        #if DEBUG
            print("[MockCube] \(message)")
        #endif
    }
}

// MARK: - 実行

/// ブロックのプログラムを上から順に実行する
@MainActor
@Observable
final class ProgramRunner {
    private(set) var isRunning = false
    /// 実行中のブロック(画面で強調する)。「同時にやる」では複数になる
    private(set) var activeBlockIDs = Set<UUID>()

    private let cube: CubeCommanding
    private var task: Task<Void, Never>?
    /// 「もし」のブロックごとに、前回通った時の出来事の回数
    private var seenEventCounts = [UUID: Int]()
    /// 実行を始めた時の出来事の回数(「もし」を初めて通る時の基準)
    private var startEventCounts = [CubeEvent: Int]()
    /// モーターが回り続けているか(「〜し続ける」の後に止めていない)
    private var isMotorRunning = false
    /// ライトがついたままか
    private var isLightOn = false

    init(cube: CubeCommanding) {
        self.cube = cube
    }

    func start(_ program: BlockProgram) {
        stop()
        isRunning = true
        seenEventCounts = [:]
        isMotorRunning = false
        isLightOn = false
        startEventCounts = Dictionary(uniqueKeysWithValues: CubeEvent.allCases.map { ($0, cube.eventCount($0)) })
        task = Task { [weak self] in
            do {
                try await self?.run(program.blocks)
                // 最後まで進んでも、動き続けている・光っている時はその様子を見せたまま、ストップを押すまで待つ
                // (すぐに止めると「前進し続ける」や「ライトを赤にする」で終わるプログラムが一瞬で終わってしまう)
                while self?.isMotorRunning == true || self?.isLightOn == true {
                    try await Task.sleep(for: .seconds(60))
                }
            } catch {
                // ストップされた
                return
            }
            self?.finish()
        }
    }

    func stop() {
        guard isRunning else {
            return
        }
        task?.cancel()
        task = nil
        finish()
    }

    private func finish() {
        task = nil
        cube.stopMotor()
        cube.lightOff()
        cube.stopSound()
        isRunning = false
        activeBlockIDs = []
    }

    private func run(_ blocks: [Block]) async throws {
        for block in blocks {
            try Task.checkCancellation()
            try await execute(block)
        }
    }

    private func execute(_ block: Block) async throws {
        // C型のブロックは中のブロックを強調するので、自分は強調しない
        if !block.kind.isContainer {
            activeBlockIDs.insert(block.id)
        }
        defer { activeBlockIDs.remove(block.id) }

        switch block.kind {
        case let .move(direction, speed, seconds):
            setMotor(direction, speed: speed)
            try await sleep(seconds)
            stopMotor()
        case let .moveForever(direction, speed):
            setMotor(direction, speed: speed)
            isMotorRunning = true
        case .stop:
            stopMotor()
        case let .stopFor(seconds):
            stopMotor()
            try await sleep(seconds)
        case let .light(color):
            cube.setLight(color)
            isLightOn = true
        case .lightOff:
            cube.lightOff()
            isLightOn = false
        case let .sound(id):
            cube.playSoundEffect(id)
            try await sleep(0.3)
        case let .note(note, seconds):
            cube.playNote(note, seconds: seconds)
            try await sleep(seconds)
        case let .wait(seconds):
            try await sleep(seconds)
        case let .waitUntil(event):
            let start = cube.eventCount(event)
            while cube.eventCount(event) == start {
                try await sleep(0.05)
            }
        case let .repeatCount(count):
            for _ in 0 ..< count {
                try await runLoopBody(block)
            }
        case .forever:
            while true {
                try await runLoopBody(block)
            }
        case .together:
            // 中のブロックを1つずつ別々に同時に実行する(同じモーターへの命令は後から書いたものが勝つ)
            try await withThrowingTaskGroup(of: Void.self) { group in
                for child in block.children {
                    group.addTask { @MainActor in
                        try await self.execute(child)
                    }
                }
                try await group.waitForAll()
            }
        case let .ifEvent(event):
            let previous = seenEventCounts[block.id] ?? startEventCounts[event] ?? 0
            let current = cube.eventCount(event)
            seenEventCounts[block.id] = current
            if current > previous {
                try await run(block.children)
            }
        }
    }

    /// くりかえしの中身を1回実行する。一瞬で終わる中身でcubeへの書き込みが詰まらないよう、1回あたり最低0.1秒かける
    private func runLoopBody(_ block: Block) async throws {
        let start = ContinuousClock.now
        try await run(block.children)
        let elapsed = ContinuousClock.now - start
        if elapsed < .milliseconds(100) {
            try await Task.sleep(for: .milliseconds(100) - elapsed)
        }
    }

    private func stopMotor() {
        cube.stopMotor()
        isMotorRunning = false
    }

    private func setMotor(_ direction: MoveDirection, speed: Int) {
        let value = Self.motorValue(percent: speed)
        switch direction {
        case .forward: cube.setMotor(left: value, right: value)
        case .backward: cube.setMotor(left: -value, right: -value)
        case .turnRight: cube.setMotor(left: value, right: -value)
        case .turnLeft: cube.setMotor(left: -value, right: value)
        }
    }

    /// 0〜100%をモーターの指示値にする。仕様では8未満は動かず、115以上は同じ速さなので8〜115に割り当てる
    static func motorValue(percent: Int) -> Int {
        let clamped = min(max(percent, 0), 100)
        return 8 + Int((Double(107 * clamped) / 100).rounded())
    }

    private func sleep(_ seconds: Double) async throws {
        try await Task.sleep(for: .milliseconds(Int(seconds * 1000)))
    }
}
