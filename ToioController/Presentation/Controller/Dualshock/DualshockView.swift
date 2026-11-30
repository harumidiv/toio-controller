//
//  DualshockView.swift
//  ToioController
//

import SwiftUI

/// ゲームコントローラで操作している間に表示する画面
struct DualshockView: View {
    var onClose: () -> Void = {}

    var body: some View {
        RailScreen(top: .close(label: R.string.localizeString.controllerDialogButtonText(), action: onClose)) {
            Image("gameController")
                .resizable()
                .scaledToFit()
                .frame(maxWidth: 500, maxHeight: 300)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .accessibilityHidden(true)
        }
    }
}

#Preview(traits: .landscapeRight) {
    DualshockView()
}
