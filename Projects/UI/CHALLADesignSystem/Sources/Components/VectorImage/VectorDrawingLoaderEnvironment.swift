import CHALLAImageKit
import SwiftUI

// @Entry로 바꾸지 않는다 — 로더마다 캐시가 따로라 앱 전체가 하나를 공유해야 하는데, @Entry 기본값은 읽을 때마다 새로 만든다.
// 아래 줄은 그 자동 변환을 끄는 명령어다 (ImageLoaderEnvironment.swift와 같은 이유).
// swiftformat:disable environmentEntry

private struct CHALLAVectorDrawingLoaderKey: EnvironmentKey {
    static let defaultValue = VectorDrawingLoader()
}

public extension EnvironmentValues {

    /// ``CHALLAVectorImage``가 사용할 도안 로더. 기본값은 앱 전체가 공유하는 로더이고,
    /// 테스트·프리뷰·검수앱이 네트워크를 끊을 때 갈아끼운다.
    var challaVectorDrawingLoader: VectorDrawingLoader {
        get { self[CHALLAVectorDrawingLoaderKey.self] }
        set { self[CHALLAVectorDrawingLoaderKey.self] = newValue }
    }
}
