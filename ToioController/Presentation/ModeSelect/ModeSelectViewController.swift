//
//  ModeSelectViewController.swift
//  ToioController
//

import SwiftUI
import UIKit

/// cubeに接続した後の画面。フリーランかプログラミングかを選ぶ。
/// cubeとの接続はこの画面が持ち、閉じた時に切断する。切断された時は接続画面まで戻る
final class ModeSelectViewController: UIViewController {
    private let cubeModel: CubeModel?
    private let viewState = ModeSelectViewState()

    init(cubeModel: CubeModel?) {
        self.cubeModel = cubeModel
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    deinit {
        cubeModel?.peripheral.onBattery = nil
        cubeModel?.peripheral.disconnect()
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        title = R.string.localizeString.modeTitle()
        embed(ModeSelectView(
            state: viewState,
            onBack: { [weak self] in self?.navigationController?.popViewController(animated: true) },
            onSelect: { [weak self] mode in self?.show(mode) }
        ))

        NotificationCenter.default.addObserver(self, selector: #selector(cubeDisconnected(_:)), name: .cubeDissconect, object: nil)
        startBatteryUpdates()
    }

    private func startBatteryUpdates() {
        guard let cube = cubeModel?.peripheral else {
            #if DEVELOP || MOCK
                // cube無しでレイアウトを確認するための値
                viewState.batteryLevel = 80
            #endif
            return
        }
        cube.onBattery = { [weak self] level in
            self?.viewState.batteryLevel = level
        }
        cube.startBatteryUpdates()
    }

    private func show(_ mode: PlayMode) {
        let viewController: UIViewController
        switch mode {
        case .freeRun:
            viewController = ControlViewController(cubeModel: cubeModel)
        case .programming:
            viewController = ProgrammingViewController(cubeModel: cubeModel)
        }
        navigationController?.pushViewController(viewController, animated: true)
    }

    @objc private func cubeDisconnected(_ notification: Notification) {
        DispatchQueue.main.async {
            // フリーランやプログラミングを開いていても、この画面ごと接続画面へ戻る
            guard let navigationController = self.navigationController,
                  let index = navigationController.viewControllers.firstIndex(of: self), index > 0 else {
                return
            }
            navigationController.popToViewController(navigationController.viewControllers[index - 1], animated: true)
        }
    }
}
