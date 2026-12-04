import Network
import Observation

/// Reachability via `NWPathMonitor`. M0 stub: publishes `isConnected`; the offline banner and
/// repository integration arrive in M1. One of the allowed singletons (AGENTS.md §9).
@MainActor
@Observable
final class NetworkMonitor {
    static let shared = NetworkMonitor()

    private(set) var isConnected = true
    private(set) var isExpensive = false

    @ObservationIgnored private var monitor: NWPathMonitor?

    func start() {
        guard monitor == nil else { return }
        let monitor = NWPathMonitor()
        monitor.pathUpdateHandler = { @Sendable [weak self] path in
            let connected = path.status == .satisfied
            let expensive = path.isExpensive
            Task { @MainActor in
                self?.update(isConnected: connected, isExpensive: expensive)
            }
        }
        monitor.start(queue: DispatchQueue(label: "com.andyaziri.joylogue.network-monitor"))
        self.monitor = monitor
    }

    func stop() {
        monitor?.cancel()
        monitor = nil
    }

    private func update(isConnected: Bool, isExpensive: Bool) {
        self.isConnected = isConnected
        self.isExpensive = isExpensive
    }
}
