import CoreGraphics
import CoreMotion

/// AirPods baş hareketini dinler, saniyede bir pitch'i monitöre iletir.
@MainActor
final class HeadTracker: NSObject, CMHeadphoneMotionManagerDelegate {
    private let manager = CMHeadphoneMotionManager()
    private let monitor: PostureMonitor
    private var lastForward = Date.distantPast

    init(monitor: PostureMonitor) {
        self.monitor = monitor
        super.init()
        manager.delegate = self
        manager.startDeviceMotionUpdates(to: .main) { [weak self] motion, _ in
            guard let motion else { return }
            let pitch = motion.attitude.pitch * 180 / .pi
            MainActor.assumeIsolated { self?.receive(pitch) }
        }
    }

    private func receive(_ pitch: Double) {
        // Uygulama AirPods zaten bağlıyken açılırsa connect olayı gelmeyebilir.
        if !monitor.isConnected { monitor.setConnected(true) }
        // ~25 Hz geliyor; saniyede bir yeter, hem kayıt hem menü çubuğu için.
        let now = Date()
        guard now.timeIntervalSince(lastForward) >= 1 else { return }
        lastForward = now
        let idle = CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: CGEventType(rawValue: ~0)!)
        monitor.record(pitch: pitch, at: now, idle: idle)
    }

    nonisolated func headphoneMotionManagerDidConnect(_ manager: CMHeadphoneMotionManager) {
        Task { @MainActor in monitor.setConnected(true) }
    }

    nonisolated func headphoneMotionManagerDidDisconnect(_ manager: CMHeadphoneMotionManager) {
        Task { @MainActor in monitor.setConnected(false) }
    }
}
