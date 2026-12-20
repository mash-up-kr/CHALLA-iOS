import SwiftUI
import UIKit

/// 네비게이션 바를 숨긴 `NavigationStack`에서 비활성화되는 스와이프 백 제스처를 복구한다.
///
/// 하위 화면이 `CHALLATopNavigation`을 직접 그리기 위해 `toolbar(.hidden, for: .navigationBar)`를
/// 적용하면, UIKit이 `interactivePopGestureRecognizer`의 시작을 막아 제스처가 동작하지 않는다.
/// SwiftUI에는 이 동작을 제어하는 API가 없어 `UINavigationController`에 직접 접근한다.
///
/// `NavigationStack`의 루트 뷰에 한 번만 적용한다 — 스택 전체가 하나의 컨트롤러를 공유하므로
/// 이후 push되는 화면에도 그대로 적용된다.
struct InteractivePopGestureEnabler: UIViewControllerRepresentable {

    func makeUIViewController(context _: Context) -> PopGestureEnablingController {
        PopGestureEnablingController()
    }

    func updateUIViewController(_: PopGestureEnablingController, context _: Context) {}
}

/// 제스처 `delegate` 역할만 담당하는 빈 컨트롤러.
///
/// 루트 화면에서 제스처가 시작되면 pop할 대상이 없어 네비게이션이 멈추므로,
/// 스택에 화면이 쌓여 있을 때만 제스처를 허용한다.
final class PopGestureEnablingController: UIViewController, UIGestureRecognizerDelegate {

    override func viewDidLoad() {
        super.viewDidLoad()
        // 터치를 가로채지 않는다 — 제스처 설정 외에는 화면에 관여하지 않는다.
        view.isUserInteractionEnabled = false
    }

    override func didMove(toParent parent: UIViewController?) {
        super.didMove(toParent: parent)
        enableInteractivePop()
    }

    override func viewDidAppear(_ animated: Bool) {
        super.viewDidAppear(animated)
        // 뷰 계층에 편입되는 시점이 상황에 따라 달라 두 시점 모두에서 설정한다.
        enableInteractivePop()
    }

    /// iOS 26 화면 중간 스와이프의 delegate. 제스처는 delegate를 약하게 잡아 여기서 붙들고 있는다.
    private var contentPopDelegate: ContentPopGestureDelegate?

    private func enableInteractivePop() {
        guard let navigationController else { return }
        if let gesture = navigationController.interactivePopGestureRecognizer {
            gesture.isEnabled = true
            gesture.delegate = self
        }
        if #available(iOS 26, *),
           let gesture = navigationController.interactiveContentPopGestureRecognizer,
           gesture.delegate !== contentPopDelegate {
            let delegate = ContentPopGestureDelegate(navigationController: navigationController, system: gesture.delegate)
            contentPopDelegate = delegate
            gesture.delegate = delegate
        }
    }

    func gestureRecognizerShouldBegin(_: UIGestureRecognizer) -> Bool {
        (navigationController?.viewControllers.count ?? 0) > 1
    }
}

/// iOS 26 화면 중간 스와이프(`interactiveContentPopGestureRecognizer`)에 가장자리 스와이프와 같은 조건을 건다.
///
/// 가장자리 스와이프와 달리 시스템 delegate를 버리지 않는다. 화면 중간에서 시작하는 제스처라
/// 가로 스크롤 뷰(사진 넘기기 등)와의 충돌 판단을 시스템 delegate가 맡고 있다.
/// 여기서는 "스택에 화면이 2개 이상일 때만"을 더하고, 나머지 판단은 시스템 delegate에 넘긴다.
private final class ContentPopGestureDelegate: NSObject, UIGestureRecognizerDelegate {

    private weak var navigationController: UINavigationController?
    private weak var system: (any UIGestureRecognizerDelegate)?

    init(navigationController: UINavigationController, system: (any UIGestureRecognizerDelegate)?) {
        self.navigationController = navigationController
        self.system = system
    }

    func gestureRecognizerShouldBegin(_ gesture: UIGestureRecognizer) -> Bool {
        guard (navigationController?.viewControllers.count ?? 0) > 1 else { return false }
        return system?.gestureRecognizerShouldBegin?(gesture) ?? true
    }

    /// 이 타입이 구현하지 않은 delegate 메서드는 시스템 delegate가 받는다.
    override func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || (system?.responds(to: selector) ?? false)
    }

    override func forwardingTarget(for selector: Selector!) -> Any? {
        system?.responds(to: selector) == true ? system : nil
    }
}
