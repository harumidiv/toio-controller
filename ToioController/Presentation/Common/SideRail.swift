//
//  SideRail.swift
//  ToioController
//

import SwiftUI

// MARK: - 色

enum Palette {
    static let rail = Color(hex: 0x00C8F4)
    static let railInk = Color(hex: 0x06323D)
    static let ink = Color(hex: 0x14262E)
    static let secondaryInk = Color(hex: 0x4A5A61)
    static let chevron = Color(hex: 0x8A979C)
    static let subtleBackground = Color(hex: 0xF5F8F9)
    static let border = Color(hex: 0xE3EAED)
    static let pad = Color(hex: 0xF4B400)
    static let padInk = Color(hex: 0x3A2A00)
    static let padBackground = Color(hex: 0xFFF8E1)
    static let action = Color(hex: 0x98BA42)
    static let actionInk = Color(hex: 0x1E2A0C)
    static let retry = Color(hex: 0xE3E8EA)
    static let connected = Color(hex: 0x1E9E5A)
    static let disconnected = Color(hex: 0x8A979C)
    /// 操作できない状態のボタンの背景と文字
    static let disabled = Color(hex: 0xE4E9EB)
    static let disabledInk = Color(hex: 0x9AA6AB)
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255,
                  green: Double((hex >> 8) & 0xFF) / 255,
                  blue: Double(hex & 0xFF) / 255)
    }
}

// MARK: - サイドレール付きの画面

/// レールの一番上に置くもの
enum RailTop {
    /// 前の画面に戻るボタン
    case back(label: String, action: () -> Void)
    /// モーダルで重ねた画面を閉じるボタン
    case close(label: String, action: () -> Void)
    /// 戻り先のない画面(最初の画面)。押せるものと誤解されないよう何も置かない
    case none
}

/// サイドレールの大きさ
enum RailLayout {
    static let width: CGFloat = 68
    /// レールと内容の間隔
    static let spacing: CGFloat = 24
    /// 上下の余白
    static let verticalPadding: CGFloat = 12
}

/// 画面がレールに出したいもの。RailNavigationControllerが画面の切り替えに合わせて表示する
struct RailConfig: Equatable {
    /// 値が変わるたびに必ず通知するための識別子(閉じるボタンなどのクロージャは比較できないため)
    private let id = UUID()
    let top: RailTop
    let background: Color
    let bottom: AnyView

    init(top: RailTop, background: Color, bottom: AnyView) {
        self.top = top
        self.background = background
        self.bottom = bottom
    }

    static func == (lhs: RailConfig, rhs: RailConfig) -> Bool {
        lhs.id == rhs.id
    }
}

struct RailConfigKey: PreferenceKey {
    static let defaultValue: RailConfig? = nil

    static func reduce(value: inout RailConfig?, nextValue: () -> RailConfig?) {
        value = nextValue() ?? value
    }
}

extension EnvironmentValues {
    /// レールをRailNavigationControllerが固定で表示しているか。falseなら画面が自分でレールを描く(Preview用)
    @Entry var isRailHosted = false
}

/// 左端にサイドレール、右側に内容を置く画面の共通レイアウト。
/// アプリ内ではレールはRailNavigationControllerが固定で表示し、画面の切り替えではボタンだけが入れ替わる
struct RailScreen<Bottom: View, Content: View>: View {
    private let top: RailTop
    private let background: Color
    private let bottom: Bottom
    private let content: Content
    @Environment(\.isRailHosted) private var isRailHosted

    init(top: RailTop,
         background: Color = .white,
         @ViewBuilder bottom: () -> Bottom,
         @ViewBuilder content: () -> Content) {
        self.top = top
        self.background = background
        self.bottom = bottom()
        self.content = content()
    }

    var body: some View {
        HStack(spacing: RailLayout.spacing) {
            if isRailHosted {
                // レールの場所を空けておく
                Color.clear.frame(width: RailLayout.width)
            } else {
                SideRail(top: top) { bottom }
            }
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .padding(.vertical, RailLayout.verticalPadding)
        // 右側にセーフエリアがない画面(iPhone Duoの外側の画面など)でも端にくっつかないようにする
        .padding(.trailing, 16)
        .background(background.ignoresSafeArea())
        .preference(key: RailConfigKey.self, value: RailConfig(top: top, background: background, bottom: AnyView(bottom)))
    }
}

extension RailScreen where Bottom == EmptyView {
    init(top: RailTop, background: Color = .white, @ViewBuilder content: () -> Content) {
        self.init(top: top, background: background, bottom: { EmptyView() }, content: content)
    }
}

/// RailNavigationControllerが画面ごとに重ねて表示する、レールとその左側の背景。
/// 画面の端からの余白(セーフエリア)はinsetsで受け取り、どの画面でもレールが同じ位置に来るようにする
struct RailPanel: View {
    let slot: RailSlot
    let insets: RailInsets

    var body: some View {
        let config = slot.config
        SideRail(top: config?.top ?? .none) {
            config?.bottom ?? AnyView(EmptyView())
        }
        .padding(.leading, insets.value.leading)
        .padding(.top, insets.value.top + RailLayout.verticalPadding)
        .padding(.bottom, insets.value.bottom + RailLayout.verticalPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(config?.background ?? .white)
    }
}

/// 画面の端からの余白。RailNavigationControllerが更新する
@Observable
final class RailInsets {
    var value = EdgeInsets()
}

/// 画面ごとのレールの内容。embed()した画面のRailScreenから届く
@Observable
final class RailSlot {
    var config: RailConfig?
}

/// 左端の縦長のメニュー
struct SideRail<Bottom: View>: View {
    let top: RailTop
    @ViewBuilder let bottom: Bottom

    var body: some View {
        VStack {
            switch top {
            case let .back(label, action):
                RailButton(systemImage: "chevron.left", label: label, isHighlighted: true, onTap: action)
            case let .close(label, action):
                RailButton(systemImage: "xmark", label: label, isHighlighted: true, onTap: action)
            case .none:
                EmptyView()
            }
            Spacer()
            VStack(spacing: 8) {
                bottom
            }
        }
        .padding(.vertical, 10)
        .frame(width: RailLayout.width)
        .frame(maxHeight: .infinity)
        .background(Palette.rail, in: RoundedRectangle(cornerRadius: 26, style: .continuous))
    }
}

/// サイドレールに置くアイコンボタン
struct RailButton: View {
    let systemImage: String
    let label: String
    var isHighlighted = false
    let onTap: () -> Void

    var body: some View {
        Button { onTap() } label: {
            Image(systemName: systemImage)
                .font(.system(size: 22, weight: .semibold))
                .foregroundStyle(Palette.railInk)
                .frame(width: 48, height: 48)
                .background(isHighlighted ? Color.white.opacity(0.55) : Color.clear,
                            in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(label)
    }
}

/// 内容エリアの見出し
struct RailTitle: View {
    let text: String

    var body: some View {
        Text(text)
            .font(.system(size: 22, weight: .heavy))
            .foregroundStyle(Palette.ink)
            .accessibilityAddTraits(.isHeader)
    }
}
