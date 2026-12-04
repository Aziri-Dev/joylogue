import Foundation
import UIKit

/// The device line in feedback mails ("iPhone18,1", "iOS 26.2").
nonisolated struct DeviceInfo: Equatable, Sendable {
    let model: String
    let systemName: String
    let systemVersion: String

    @MainActor
    static var current: DeviceInfo {
        DeviceInfo(model: machineIdentifier, systemName: UIDevice.current.systemName, systemVersion: UIDevice.current.systemVersion)
    }

    /// The hardware identifier (`utsname.machine`), or the simulated one on the simulator.
    private static var machineIdentifier: String {
        if let simulated = ProcessInfo.processInfo.environment["SIMULATOR_MODEL_IDENTIFIER"] { return simulated }
        var info = utsname()
        uname(&info)
        return withUnsafeBytes(of: &info.machine) { bytes in
            String(decoding: bytes.prefix { $0 != 0 }, as: UTF8.self)
        }
    }
}
