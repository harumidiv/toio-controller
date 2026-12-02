//
//  ModeSelectView.swift
//  ToioController
//

import SwiftUI

enum PlayMode: CaseIterable {
    case freeRun, programming
}

/// 画面の表示状態。ModeSelectViewControllerが更新する
@Observable
final class ModeSelectViewState {
    /// cubeの電池残量(0〜100%)。まだ読み取れていなければnil
    var batteryLevel: Int?
}

/// cubeに接続した後に、フリーランかプログラミングかを選ぶ画面
struct ModeSelectView: View {
    let state: ModeSelectViewState
    var onBack: () -> Void = {}
    var onSelect: (PlayMode) -> Void = { _ in }

    var body: some View {
        RailScreen(top: .back(label: R.string.localizeString.controllerRailBack(), action: onBack)) {
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    RailTitle(text: R.string.localizeString.modeTitle())
                    Spacer()
                    if let level = state.batteryLevel {
                        BatteryBadge(level: level)
                    }
                }
                HStack(spacing: 14) {
                    ForEach(PlayMode.allCases, id: \.self) { mode in
                        ModeCard(mode: mode) { onSelect(mode) }
                    }
                }
                .frame(maxHeight: .infinity)
            }
            .padding(.top, 6)
        }
    }
}

private struct ModeCard: View {
    let mode: PlayMode
    let onTap: () -> Void

    var body: some View {
        Button { onTap() } label: {
            VStack(alignment: .leading, spacing: 8) {
                Image(systemName: mode.systemImage)
                    .font(.system(size: 30, weight: .bold))
                    .foregroundStyle(mode.ink)
                    .frame(width: 60, height: 60)
                    .background(mode.accent, in: RoundedRectangle(cornerRadius: 18, style: .continuous))
                Spacer(minLength: 0)
                Text(mode.title)
                    .font(.system(size: 22, weight: .heavy))
                    .foregroundStyle(Palette.ink)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                HStack(alignment: .bottom) {
                    Text(mode.description)
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundStyle(Palette.secondaryInk)
                        // 説明が1行のカードと2行のカードでタイトルの高さがそろうよう、2行分の場所を取る
                        .lineLimit(2, reservesSpace: true)
                        .minimumScaleFactor(0.8)
                    Spacer(minLength: 8)
                    Image(systemName: "chevron.right")
                        .font(.system(size: 15, weight: .heavy))
                        .foregroundStyle(mode.accent)
                }
            }
            .padding(20)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
            .background(mode.background, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(mode.accent.opacity(0.35), lineWidth: 2))
            .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        }
        .buttonStyle(PressScaleButtonStyle())
        .accessibilityElement(children: .combine)
    }
}

private struct PressScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.97 : 1)
            .animation(.easeOut(duration: 0.1), value: configuration.isPressed)
    }
}

/// cubeの電池残量
private struct BatteryBadge: View {
    let level: Int

    var body: some View {
        HStack(spacing: 6) {
            // iPhoneの電池と見分けられるよう、cubeのアイコンと「cubeの電池残量」を添える
            Image(systemName: "cube.fill")
                .font(.system(size: 13, weight: .semibold))
                .foregroundStyle(isLow ? Color(hex: 0xC62828) : Color(hex: 0x0B6E87))
            Text(R.string.localizeString.modeBattery())
                .font(.system(size: 12, weight: .bold))
                .foregroundStyle(isLow ? Color(hex: 0xC62828) : Palette.secondaryInk)
                .lineLimit(1)
            Image(systemName: symbol)
                .font(.system(size: 15, weight: .semibold))
                .padding(.leading, 2)
            Text("\(level)%")
                .font(.system(size: 14, weight: .heavy))
                .monospacedDigit()
        }
        .foregroundStyle(isLow ? Color(hex: 0xC62828) : Palette.ink)
        .padding(.horizontal, 12)
        .frame(height: 32)
        .background(isLow ? Color(hex: 0xFDECEA) : Palette.subtleBackground, in: Capsule())
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(R.string.localizeString.modeBattery())
        .accessibilityValue("\(level)%")
    }

    private var isLow: Bool { level <= 20 }

    private var symbol: String {
        switch level {
        case 88...: return "battery.100"
        case 63...: return "battery.75"
        case 38...: return "battery.50"
        case 13...: return "battery.25"
        default: return "battery.0"
        }
    }
}

private extension PlayMode {
    var title: String {
        switch self {
        case .freeRun: return R.string.localizeString.modeFreeRun()
        case .programming: return R.string.localizeString.programmingTitle()
        }
    }

    var description: String {
        switch self {
        case .freeRun: return R.string.localizeString.modeFreeRunDescription()
        case .programming: return R.string.localizeString.modeProgrammingDescription()
        }
    }

    var systemImage: String {
        switch self {
        case .freeRun: return "gamecontroller.fill"
        case .programming: return "puzzlepiece.extension.fill"
        }
    }

    /// アイコンの背景(コントローラ画面の十字キー、プログラミングの動きブロックの色に合わせる)
    var accent: Color {
        switch self {
        case .freeRun: return Palette.pad
        case .programming: return Color(hex: 0x4C97FF)
        }
    }

    var ink: Color {
        switch self {
        case .freeRun: return Palette.padInk
        case .programming: return .white
        }
    }

    var background: Color {
        switch self {
        case .freeRun: return Palette.padBackground
        case .programming: return Color(hex: 0xEAF2FF)
        }
    }
}

#Preview(traits: .landscapeRight) {
    let state = ModeSelectViewState()
    state.batteryLevel = 80
    return ModeSelectView(state: state)
}
