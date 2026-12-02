//
//  RailNavigationController.swift
//  ToioController
//

import SwiftUI
import UIKit

/// 各画面はサイドレールの戻るボタンで遷移するので、ナビゲーションバーを常に隠す。
/// バーを隠すと標準ではスワイプで戻れなくなるため、ジェスチャーは自前で有効にしておく。
///
/// サイドレールは画面と一緒に動かないよう、この中で画面の上に固定で重ねて表示する。
/// 画面を切り替える時は、次の画面のレールを遷移のアニメーションに合わせてフェードインする
/// (スワイプで戻る時は指の動きに合わせて切り替わり、途中でやめると元に戻る)
final class RailNavigationController: UINavigationController, UIGestureRecognizerDelegate, UINavigationControllerDelegate {
    private struct Panel {
        weak var viewController: UIViewController?
        let host: UIHostingController<RailPanel>
    }

    private var panels = [Panel]()
    private let insets = RailInsets()
    /// いま表示しているレール
    private weak var currentPanelHost: UIHostingController<RailPanel>?

    override func viewDidLoad() {
        super.viewDidLoad()
        setNavigationBarHidden(true, animated: false)
        interactivePopGestureRecognizer?.delegate = self
        delegate = self
    }

    override func viewWillAppear(_ animated: Bool) {
        super.viewWillAppear(animated)
        // 起動時など、遷移の通知より前に表示される画面のレールを出しておく
        if currentPanelHost == nil, let topViewController {
            showPanel(for: topViewController)
        }
    }

    override func viewDidLayoutSubviews() {
        super.viewDidLayoutSubviews()
        let safeArea = view.safeAreaInsets
        let value = EdgeInsets(top: safeArea.top, leading: safeArea.left, bottom: safeArea.bottom, trailing: safeArea.right)
        if insets.value != value {
            insets.value = value
        }
        // 画面の切り替えで遷移用のビューが前に出てきても、レールを一番手前に保つ
        panels.forEach { view.bringSubviewToFront($0.host.view) }
        if let currentPanelHost {
            view.bringSubviewToFront(currentPanelHost.view)
        }
    }

    func gestureRecognizerShouldBegin(_ gestureRecognizer: UIGestureRecognizer) -> Bool {
        // 最初の画面では戻り先がないので開始しない
        return viewControllers.count > 1
    }

    // MARK: - UINavigationControllerDelegate

    func navigationController(_ navigationController: UINavigationController, willShow viewController: UIViewController, animated: Bool) {
        let fromHost = currentPanelHost
        let toHost = panelHost(for: viewController)
        guard toHost !== fromHost else {
            return
        }
        currentPanelHost = toHost
        view.bringSubviewToFront(toHost.view)

        guard animated, fromHost != nil, let coordinator = transitionCoordinator else {
            toHost.view.alpha = 1
            syncPanelToTopAfterTransition()
            return
        }
        // 前のレールは残したまま、上に重ねた次のレールを不透明にしていく(レールの青が透けないようにするため)
        toHost.view.alpha = 0
        coordinator.animate(alongsideTransition: { _ in
            toHost.view.alpha = 1
        }, completion: { [weak self] _ in
            self?.syncPanelToTopAfterTransition()
        })
    }

    func navigationController(_ navigationController: UINavigationController, didShow viewController: UIViewController, animated: Bool) {
        syncPanelToTopAfterTransition()
    }

    // MARK: - Private

    /// 遷移が終わったら、実際に一番上にある画面のレールを表示して、閉じた画面のレールを片付ける。
    /// スワイプで戻るのを途中でやめた時は、完了の通知の時点では画面の並びがまだ元に戻っておらず、
    /// didShowにも戻り先の画面が渡されるため、通知の引数ではなく次のタイミングのtopViewControllerに合わせる
    private func syncPanelToTopAfterTransition() {
        DispatchQueue.main.async { [weak self] in
            guard let self else {
                return
            }
            if let coordinator = self.transitionCoordinator {
                // まだ遷移中なら終わってからやり直す
                coordinator.animate(alongsideTransition: nil) { [weak self] _ in
                    self?.syncPanelToTopAfterTransition()
                }
                return
            }
            guard let top = self.topViewController else {
                return
            }
            self.showPanel(for: top)
            self.removeUnusedPanels()
        }
    }

    private func showPanel(for viewController: UIViewController) {
        let host = panelHost(for: viewController)
        host.view.alpha = 1
        currentPanelHost = host
        view.bringSubviewToFront(host.view)
    }

    private func panelHost(for viewController: UIViewController) -> UIHostingController<RailPanel> {
        if let panel = panels.first(where: { $0.viewController === viewController }) {
            return panel.host
        }
        let host = UIHostingController(rootView: RailPanel(slot: viewController.railSlot, insets: insets))
        // 余白はRailInsetsで渡すので、SwiftUI側ではセーフエリアを使わない
        host.safeAreaRegions = []
        host.view.backgroundColor = .clear
        host.view.translatesAutoresizingMaskIntoConstraints = false
        // 画面遷移のジェスチャーを受け付けられるよう、子ViewControllerにはせずビューだけを重ねる
        view.addSubview(host.view)
        NSLayoutConstraint.activate([
            host.view.leadingAnchor.constraint(equalTo: view.leadingAnchor),
            host.view.topAnchor.constraint(equalTo: view.topAnchor),
            host.view.bottomAnchor.constraint(equalTo: view.bottomAnchor),
            host.view.trailingAnchor.constraint(equalTo: view.safeAreaLayoutGuide.leadingAnchor, constant: RailLayout.width),
        ])
        panels.append(Panel(viewController: viewController, host: host))
        return host
    }

    /// 閉じた画面のレールを片付け、表示中以外のレールを隠す
    private func removeUnusedPanels() {
        panels.removeAll { panel in
            let isAlive = panel.viewController.map { viewControllers.contains($0) } ?? false
            if !isAlive {
                panel.host.view.removeFromSuperview()
            } else if panel.host !== currentPanelHost {
                panel.host.view.alpha = 0
            }
            return !isAlive
        }
    }
}
