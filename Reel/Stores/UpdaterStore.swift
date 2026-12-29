import SwiftUI
import Sparkle

@MainActor
@Observable
final class UpdaterStore {
    private let updaterController: SPUStandardUpdaterController?

    init() {
        if Bundle.main.isReelPreview || ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil {
            updaterController = nil
        } else {
            updaterController = SPUStandardUpdaterController(startingUpdater: true, updaterDelegate: nil, userDriverDelegate: nil)
        }
    }

    /// 수동으로 업데이트 확인을 트리거합니다.
    func checkForUpdates() {
        updaterController?.checkForUpdates(nil)
    }
}
