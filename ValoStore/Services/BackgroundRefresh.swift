import BackgroundTasks
import Foundation

/// Refresh toko di background (pola VST WorkManager, versi iOS):
/// BGAppRefreshTask dijadwalkan sesudah reset toko (07:05 WIB).
/// iOS menentukan waktu jalan sebenarnya secara oportunistik —
/// tugas ini meminta sistem menjalankannya sedini mungkin sesudah jam itu.
enum BackgroundRefresh {
    static let taskIdentifier = "com.yogaxdd.valostoretracker.refresh"

    static func register(store: AppStore) {
        BGTaskScheduler.shared.register(forTaskWithIdentifier: taskIdentifier, using: nil) { task in
            guard let refreshTask = task as? BGAppRefreshTask else {
                task.setTaskCompleted(success: false)
                return
            }
            schedule()
            let work = Task { @MainActor in
                let ok = await store.backgroundRefresh()
                refreshTask.setTaskCompleted(success: ok)
            }
            refreshTask.expirationHandler = {
                work.cancel()
            }
        }
    }

    static func schedule() {
        let request = BGAppRefreshTaskRequest(identifier: taskIdentifier)
        request.earliestBeginDate = nextResetDate()
        try? BGTaskScheduler.shared.submit(request)
    }

    /// Reset toko berikutnya: 07:05 waktu lokal (00:00 UTC = 07:00 WIB).
    private static func nextResetDate() -> Date {
        let calendar = Calendar.current
        var comps = calendar.dateComponents([.year, .month, .day], from: Date())
        comps.hour = 7
        comps.minute = 5
        comps.second = 0
        var next = calendar.date(from: comps) ?? Date().addingTimeInterval(3600)
        if next <= Date() {
            next = calendar.date(byAdding: .day, value: 1, to: next) ?? next.addingTimeInterval(86400)
        }
        return next
    }
}
