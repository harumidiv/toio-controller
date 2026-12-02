//
//  ControllerIllustration.swift
//  ToioController
//

import SwiftUI

/// 押されたボタンが光る、立体風のゲームコントローラの絵。
/// 400x270の座標で描き、visibleRectの範囲を表示する大きさいっぱいに拡大する(下を切り取って大きく見せる時に使う)
struct ControllerIllustration: View {
    let state: GamepadInputState
    var visibleRect = CGRect(x: 0, y: 0, width: 400, height: 270)

    var body: some View {
        GeometryReader { geometry in
            let scale = geometry.size.width / visibleRect.width
            canvas
                .frame(width: 400, height: 270, alignment: .topLeading)
                .scaleEffect(scale, anchor: .topLeading)
                .offset(x: -visibleRect.minX * scale, y: -visibleRect.minY * scale)
        }
        .accessibilityHidden(true)
    }

    private var canvas: some View {
        ZStack(alignment: .topLeading) {
            Ellipse().fill(Color.black.opacity(0.16))
                .place(x: 32, y: 243, width: 336, height: 22)
            // L1・R1は割り当てがないので光らせない
            ForEach([85.0, 235.0], id: \.self) { x in
                RoundedRectangle(cornerRadius: 12).fill(Style.key(size: 80)).stroke(Style.edge, lineWidth: 1.2)
                    .place(x: x, y: 24, width: 80, height: 24)
            }
            ControllerBodyShape(path: .body)
                .fill(LinearGradient(colors: [Color(hex: 0xFBFCFD), Color(hex: 0xC3CED4)], startPoint: .top, endPoint: .bottom))
                .stroke(Style.edge, lineWidth: 1.4)
            ControllerBodyShape(path: .highlight).fill(Color.white.opacity(0.45))
            RoundedRectangle(cornerRadius: 12).fill(Style.socket.opacity(0.5))
                .place(x: 160, y: 54, width: 80, height: 48)
            // OPTIONSも割り当てがないので光らせない
            Capsule().fill(Style.key(size: 22)).stroke(Style.edge, lineWidth: 1.2)
                .place(x: 246, y: 44, width: 16, height: 22)
            directionPad
            ForEach(FaceButton.allCases, id: \.self) { button in
                faceButton(button)
            }
            stick(center: CGPoint(x: 150, y: 150), tilt: state.leftStick)
            stick(center: CGPoint(x: 250, y: 150), tilt: state.rightStick)
        }
        .frame(width: 400, height: 270, alignment: .topLeading)
    }

    // MARK: - 十字キー

    private var directionPad: some View {
        ZStack(alignment: .topLeading) {
            Circle().fill(Style.socket.opacity(0.35)).place(x: 65, y: 67, width: 80, height: 80)
            arm(.up, x: 93, y: 66, width: 24, height: 27, corners: RectangleCornerRadii(topLeading: 6, topTrailing: 6), arrow: 0)
            arm(.down, x: 93, y: 117, width: 24, height: 27, corners: RectangleCornerRadii(bottomLeading: 6, bottomTrailing: 6), arrow: 180)
            arm(.left, x: 70, y: 93, width: 23, height: 24, corners: RectangleCornerRadii(topLeading: 6, bottomLeading: 6), arrow: 270)
            arm(.right, x: 117, y: 93, width: 23, height: 24, corners: RectangleCornerRadii(bottomTrailing: 6, topTrailing: 6), arrow: 90)
            Rectangle().fill(Style.key(size: 24)).place(x: 93, y: 93, width: 24, height: 24)
        }
    }

    private func arm(_ button: GamepadButton, x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat,
                     corners: RectangleCornerRadii, arrow: Double) -> some View {
        let isOn = state.pressed.contains(button)
        let shape = UnevenRoundedRectangle(cornerRadii: corners, style: .continuous)
        return ZStack {
            shape.fill(Style.padColor).blur(radius: 6).opacity(isOn ? 0.7 : 0)
            shape.fill(isOn ? AnyShapeStyle(Style.padColor) : AnyShapeStyle(Style.key(size: 27))).stroke(Style.edge, lineWidth: 1.2)
            ArrowShape().fill(isOn ? Color.white : Style.ink.opacity(0.35))
                .frame(width: 10, height: 8)
                .rotationEffect(.degrees(arrow))
        }
        .place(x: x, y: y, width: width, height: height)
        .animation(.easeOut(duration: 0.1), value: isOn)
    }

    // MARK: - △○×□

    private func faceButton(_ face: FaceButton) -> some View {
        let isOn = state.pressed.contains(face.button)
        let center = face.center
        return ZStack {
            Circle().fill(Style.socket).frame(width: 32, height: 32).offset(y: 2)
            Circle().fill(RadialGradient(colors: [face.color.opacity(0.9), face.color.opacity(0)], center: .center, startRadius: 0, endRadius: 27))
                .frame(width: 54, height: 54)
                .opacity(isOn ? 0.55 : 0)
            Circle().fill(isOn ? AnyShapeStyle(face.color) : AnyShapeStyle(Style.key(size: 30))).stroke(Style.edge, lineWidth: 1.2)
                .frame(width: 30, height: 30)
                .offset(y: isOn ? 1.5 : 0)
            face.symbol
                .stroke(isOn ? Color.white : face.color, style: StrokeStyle(lineWidth: 2.6, lineCap: .round, lineJoin: .round))
                .frame(width: 14, height: 14)
                .offset(y: isOn ? 1.5 : 0)
        }
        .frame(width: 54, height: 54)
        .position(center)
        .animation(.easeOut(duration: 0.1), value: isOn)
    }

    // MARK: - スティック

    private func stick(center: CGPoint, tilt: CGPoint) -> some View {
        let isTilted = hypot(tilt.x, tilt.y) > 0.3
        return ZStack {
            Circle().fill(Style.socket).frame(width: 52, height: 52)
            Circle().fill(RadialGradient(colors: [Style.stickColor.opacity(0.9), Style.stickColor.opacity(0)], center: .center, startRadius: 0, endRadius: 34))
                .frame(width: 68, height: 68)
                .opacity(isTilted ? 0.55 : 0)
            ZStack {
                Circle().fill(Style.key(size: 38)).stroke(Style.edge, lineWidth: 1.2).frame(width: 38, height: 38)
                Circle().stroke(Style.ink.opacity(0.14), lineWidth: 1.5).frame(width: 24, height: 24)
            }
            .offset(x: tilt.x * 9, y: tilt.y * 9)
        }
        .frame(width: 68, height: 68)
        .position(center)
        .animation(.easeOut(duration: 0.06), value: tilt)
        .animation(.easeOut(duration: 0.12), value: isTilted)
    }
}

// MARK: - 部品

private enum Style {
    static let ink = Color(hex: 0x14262E)
    static let edge = ink.opacity(0.22)
    static let socket = ink.opacity(0.28)
    /// 十字キーはアプリの十字キーと同じ黄色で光らせる
    static let padColor = Palette.pad
    static let stickColor = Color(hex: 0x00A6CC)

    /// 左上から光が当たったような、ボタンの立体的な塗り
    static func key(size: CGFloat) -> RadialGradient {
        RadialGradient(colors: [.white, Color(hex: 0xCFD8DD)], center: UnitPoint(x: 0.38, y: 0.32), startRadius: 0, endRadius: size * 0.75)
    }
}

private enum FaceButton: CaseIterable {
    case triangle, circle, cross, square

    var button: GamepadButton {
        switch self {
        case .triangle: return .triangle
        case .circle: return .circle
        case .cross: return .cross
        case .square: return .square
        }
    }

    var center: CGPoint {
        switch self {
        case .triangle: return CGPoint(x: 295, y: 75)
        case .circle: return CGPoint(x: 325, y: 105)
        case .cross: return CGPoint(x: 295, y: 135)
        case .square: return CGPoint(x: 265, y: 105)
        }
    }

    var color: Color { GamepadButton.faceColor(button) }

    var symbol: some Shape { FaceSymbol(face: self) }
}

extension GamepadButton {
    /// △○×□の色
    static func faceColor(_ button: GamepadButton) -> Color {
        switch button {
        case .triangle: return Color(hex: 0x21B46B)
        case .circle: return Color(hex: 0xFF4D5E)
        case .cross: return Color(hex: 0x3D8BFF)
        case .square: return Color(hex: 0xE357C9)
        default: return Palette.pad
        }
    }
}

private struct FaceSymbol: Shape {
    let face: FaceButton

    func path(in rect: CGRect) -> Path {
        var path = Path()
        let r = rect.insetBy(dx: 1, dy: 1)
        switch face {
        case .triangle:
            path.move(to: CGPoint(x: r.midX, y: r.minY))
            path.addLine(to: CGPoint(x: r.maxX, y: r.maxY - 1))
            path.addLine(to: CGPoint(x: r.minX, y: r.maxY - 1))
            path.closeSubpath()
        case .circle:
            path.addEllipse(in: r)
        case .cross:
            path.move(to: CGPoint(x: r.minX, y: r.minY))
            path.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
            path.move(to: CGPoint(x: r.maxX, y: r.minY))
            path.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        case .square:
            path.addRoundedRect(in: r.insetBy(dx: 0.5, dy: 0.5), cornerSize: CGSize(width: 1.5, height: 1.5))
        }
        return path
    }
}

private struct ArrowShape: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.midX, y: rect.minY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.maxY))
        path.addLine(to: CGPoint(x: rect.minX, y: rect.maxY))
        path.closeSubpath()
        return path
    }
}

/// コントローラの本体とハイライトの形(400x270の座標)
private struct ControllerBodyShape: Shape {
    enum Kind { case body, highlight }
    let path: Kind

    func path(in rect: CGRect) -> Path {
        var p = Path()
        let s = rect.width / 400
        func pt(_ x: CGFloat, _ y: CGFloat) -> CGPoint { CGPoint(x: rect.minX + x * s, y: rect.minY + y * s) }
        func curve(_ x1: CGFloat, _ y1: CGFloat, _ x2: CGFloat, _ y2: CGFloat, _ x: CGFloat, _ y: CGFloat) {
            p.addCurve(to: pt(x, y), control1: pt(x1, y1), control2: pt(x2, y2))
        }
        switch path {
        case .body:
            p.move(to: pt(120, 40))
            curve(90, 40, 60, 50, 45, 75)
            curve(25, 110, 10, 170, 15, 215)
            curve(20, 245, 55, 255, 75, 235)
            curve(95, 215, 110, 198, 135, 190)
            p.addLine(to: pt(265, 190))
            curve(290, 198, 305, 215, 325, 235)
            curve(345, 255, 380, 245, 385, 215)
            curve(390, 170, 375, 110, 355, 75)
            curve(340, 50, 310, 40, 280, 40)
        case .highlight:
            p.move(to: pt(125, 48))
            curve(95, 48, 70, 58, 58, 80)
            curve(80, 66, 110, 62, 200, 62)
            curve(290, 62, 320, 66, 342, 80)
            curve(330, 58, 305, 48, 275, 48)
        }
        p.closeSubpath()
        return p
    }
}

private extension View {
    /// 400x270の座標の左上(x, y)に、大きさwidth x heightで置く
    func place(x: CGFloat, y: CGFloat, width: CGFloat, height: CGFloat) -> some View {
        frame(width: width, height: height).offset(x: x, y: y)
    }
}

#Preview(traits: .landscapeRight) {
    let state = GamepadInputState()
    state.pressed = [.circle, .up]
    state.leftStick = CGPoint(x: 0, y: -0.8)
    return ControllerIllustration(state: state)
        .frame(width: 600, height: 405)
        .padding()
}
