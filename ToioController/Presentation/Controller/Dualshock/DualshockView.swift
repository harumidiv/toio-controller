//
//  DualshockView.swift
//  ToioController
//

import SwiftUI

/// ゲームコントローラで操作している間に表示する画面。
/// 手に持った目線で大きく寄せたコントローラを描き、押されたボタンを光らせる
struct DualshockView: View {
    let state: GamepadInputState
    var onClose: () -> Void = {}

    var body: some View {
        RailScreen(top: .close(label: R.string.localizeString.controllerDialogButtonText(), action: onClose)) {
            ZStack(alignment: .topLeading) {
                // 下を画面の端で切り取るので、レイアウトの大きさには含めずに重ねる
                Color.clear
                    .overlay(alignment: .top) {
                        GeometryReader { geometry in
                            let width = geometry.size.width + 20
                            ControllerIllustration(state: state, visibleRect: CGRect(x: 30, y: 20, width: 340, height: 230))
                                .frame(width: width, height: width * 230 / 340)
                                .offset(x: -10, y: 50)
                        }
                    }
                HStack(spacing: 8) {
                    ForEach(ActionChip.allCases, id: \.self) { chip in
                        ActionChipView(chip: chip, isOn: state.pressed.contains(chip.button))
                    }
                }
            }
        }
    }
}

/// △○×□で何が起きるか
private enum ActionChip: CaseIterable {
    case spin, horn, zigzag, back

    var button: GamepadButton {
        switch self {
        case .spin: return .triangle
        case .horn: return .circle
        case .zigzag: return .cross
        case .back: return .square
        }
    }

    var symbol: String {
        switch self {
        case .spin: return "△"
        case .horn: return "○"
        case .zigzag: return "×"
        case .back: return "□"
        }
    }

    var label: String {
        switch self {
        case .spin: return R.string.localizeString.controllerActionSpin()
        case .horn: return R.string.localizeString.controllerActionHorn()
        case .zigzag: return R.string.localizeString.controllerActionZigzag()
        case .back: return R.string.localizeString.controllerActionBack()
        }
    }
}

private struct ActionChipView: View {
    let chip: ActionChip
    let isOn: Bool

    var body: some View {
        let color = GamepadButton.faceColor(chip.button)
        HStack(spacing: 8) {
            Text(chip.symbol)
                .font(.system(size: 15, weight: .heavy))
                .foregroundStyle(isOn ? .white : color)
                .frame(width: 30, height: 30)
                .background(isOn ? Color.white.opacity(0.25) : Color.white, in: Circle())
            Text(chip.label)
                .font(.system(size: 14, weight: .heavy))
                .foregroundStyle(isOn ? .white : Palette.ink)
                .lineLimit(1)
        }
        .padding(.leading, 7)
        .padding(.trailing, 14)
        .frame(height: 44)
        .background(isOn ? color : Color(hex: 0xF2F6F8), in: Capsule())
        .animation(.easeOut(duration: 0.1), value: isOn)
        .accessibilityElement(children: .combine)
    }
}

#Preview(traits: .landscapeRight) {
    let state = GamepadInputState()
    state.pressed = [.circle, .right]
    state.rightStick = CGPoint(x: 0.8, y: 0)
    return DualshockView(state: state)
}
