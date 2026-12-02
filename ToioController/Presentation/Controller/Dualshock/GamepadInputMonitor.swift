//
//  GamepadInputMonitor.swift
//  ToioController
//

import GameController
import QuartzCore

/// 画面に光らせて見せるゲームコントローラのボタン。
/// cubeの動きが割り当てられているものだけにする(L1・R1・OPTIONSは押しても何も起きないので光らせない)
enum GamepadButton: Hashable, CaseIterable {
    case up, down, left, right
    case triangle, circle, cross, square
}

/// ゲームコントローラの入力の状態(画面の表示用)
@Observable
final class GamepadInputState {
    var pressed = Set<GamepadButton>()
    /// スティックの傾き(-1〜1)。yは下向きが正
    var leftStick = CGPoint.zero
    var rightStick = CGPoint.zero
}

/// 接続中のゲームコントローラの入力を画面の更新ごとに読み取り、GamepadInputStateに反映する。
/// cubeを動かすDualshockのハンドラには手を加えず、読み取るだけにする
final class GamepadInputMonitor: NSObject {
    let state = GamepadInputState()
    private var displayLink: CADisplayLink?

    func start() {
        guard displayLink == nil else {
            return
        }
        let link = CADisplayLink(target: self, selector: #selector(poll))
        link.add(to: .main, forMode: .common)
        displayLink = link
    }

    /// CADisplayLinkはtargetを保持するので、画面を閉じる時に必ず止める
    func stop() {
        displayLink?.invalidate()
        displayLink = nil
        state.pressed = []
        state.leftStick = .zero
        state.rightStick = .zero
    }

    @objc private func poll() {
        guard let gamepad = GCController.controllers().lazy.compactMap(\.extendedGamepad).first else {
            return
        }
        var pressed = Set<GamepadButton>()
        let buttons: [(GCControllerButtonInput?, GamepadButton)] = [
            (gamepad.dpad.up, .up), (gamepad.dpad.down, .down), (gamepad.dpad.left, .left), (gamepad.dpad.right, .right),
            // Dualshockと同じ対応(Y: △, B: ○, A: ×, X: □)
            (gamepad.buttonY, .triangle), (gamepad.buttonB, .circle), (gamepad.buttonA, .cross), (gamepad.buttonX, .square),
        ]
        for (input, button) in buttons where input?.isPressed == true {
            pressed.insert(button)
        }
        let left = Self.point(gamepad.leftThumbstick)
        let right = Self.point(gamepad.rightThumbstick)
        // 変わった時だけ書き込み、画面の再描画を減らす
        if state.pressed != pressed {
            state.pressed = pressed
        }
        if state.leftStick != left {
            state.leftStick = left
        }
        if state.rightStick != right {
            state.rightStick = right
        }
    }

    private static func point(_ stick: GCControllerDirectionPad) -> CGPoint {
        let deadZone: Float = 0.12
        let x = abs(stick.xAxis.value) < deadZone ? 0 : stick.xAxis.value
        let y = abs(stick.yAxis.value) < deadZone ? 0 : stick.yAxis.value
        // GameControllerは上が正なので、画面の向き(下が正)に合わせる
        return CGPoint(x: CGFloat(x), y: CGFloat(-y))
    }
}
