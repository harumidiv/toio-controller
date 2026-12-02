//
//  DualshockViewController.swift
//  ToioController
//
//  Created by 佐川 晴海 on 2020/05/24.
//  Copyright © 2020 佐川晴海. All rights reserved.
//

import StoreKit
import SwiftUI
import UIKit

/// ゲームコントローラで操作している間の画面。表示はSwiftUIのDualshockViewで行う
class DualshockViewController: UIViewController {
    var controller: Dualshock!
    var dismissAction: (() -> Void)?
    /// 押されたボタンを画面で光らせるための入力の読み取り
    private let inputMonitor = GamepadInputMonitor()

    override func viewDidLoad() {
        super.viewDidLoad()

        view.backgroundColor = .white
        embed(DualshockView(state: inputMonitor.state, onClose: { [weak self] in self?.close() }))
        openAppReviewWindow()
        controller.setTimer()
        controller.isOperationPossible = true

        NotificationCenter.default.addObserver(
            self, selector: #selector(handleControllerDidDisconnect),
            name: NSNotification.Name.GCControllerDidDisconnect, object: nil
        )
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        inputMonitor.start()
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        inputMonitor.stop()
        // 閉じるボタン・スワイプ・cubeの切断のどれで閉じても、ゲームコントローラでの操作を止める
        if isMovingFromParent {
            controller.removeTimer()
            dismissAction?()
        }
    }

    private func close() {
        navigationController?.popViewController(animated: true)
    }

    /// コントローラとの接続が解除された場合
    @objc func handleControllerDidDisconnect(_ notification: Notification) {
        guard navigationController?.topViewController === self else {
            return
        }
        close()
    }

    private func openAppReviewWindow() {
        guard !UserStore.appReview else { return }
        if #available(iOS 16, *), let scene = view.window?.windowScene {
            AppStore.requestReview(in: scene)
        }
        UserStore.appReview = true
    }
}

extension DualshockViewController: DualshockOutput {
    func showSettingScreen() {
        // Nop
    }
}
