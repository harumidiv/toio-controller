//
//  ProgrammingViewController.swift
//  ToioController
//

import SwiftUI
import UIKit

/// プログラミング画面。ブロックで作ったプログラムをcubeで実行する
final class ProgrammingViewController: UIViewController {
    private let model: ProgrammingModel

    init(cubeModel: CubeModel?) {
        let commander: CubeCommanding = cubeModel.map { CubeCommander(cube: $0.peripheral) } ?? MockCubeCommander()
        model = ProgrammingModel(program: UserStore.blockProgram,
                                 runner: ProgramRunner(cube: commander),
                                 onChange: { UserStore.blockProgram = $0 })
        super.init(nibName: nil, bundle: nil)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    override func viewDidLoad() {
        super.viewDidLoad()
        view.backgroundColor = .white
        title = R.string.localizeString.programmingTitle()
        embed(ProgrammingView(model: model, onBack: { [weak self] in
            self?.navigationController?.popViewController(animated: true)
        }))
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // ブロックを左端のパレットからドラッグする時にスワイプで戻らないようにする
        navigationController?.interactivePopGestureRecognizer?.isEnabled = false
    }

    override func viewWillDisappear(_ animated: Bool) {
        super.viewWillDisappear(animated)
        navigationController?.interactivePopGestureRecognizer?.isEnabled = true
        model.runner.stop()
    }
}
