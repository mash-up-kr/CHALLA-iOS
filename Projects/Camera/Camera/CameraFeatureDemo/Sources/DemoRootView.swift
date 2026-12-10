import SwiftUI

struct DemoRootView: View {

    /// 실행 인자로 시나리오가 들어오면 그 화면만 바로 띄운다 (시뮬레이터를 탭할 수 없어서).
    let launchedScenario: DemoScenario?

    var body: some View {
        if let launchedScenario {
            CameraEntryView(scenario: launchedScenario)
        } else {
            scenarioList
        }
    }

    private var scenarioList: some View {
        NavigationStack {
            List(DemoScenario.all, id: \.label) { scenario in
                NavigationLink(scenario.label) {
                    CameraEntryView(scenario: scenario)
                        .toolbar(.hidden, for: .navigationBar)
                }
            }
            .navigationTitle("카메라 데모")
        }
    }
}

#Preview {
    DemoRootView(launchedScenario: nil)
}
