import SwiftUI
#if ENABLE_HEALTH
import HealthKit
#endif

@MainActor
final class Pulse: ObservableObject {
    @Published private(set) var value: Int?
    @Published private(set) var time: Date?
    @Published private(set) var status = String(localized: "No recent reading.")
    @Published private(set) var requesting = false
    // A local opt-in only. HealthKit never confirms whether read access was granted.
    @Published private(set) var connected = UserDefaults.standard.bool(forKey: "readPulse")

    private var connectionRevision = 0
    private var observation = HeartObservation.off

    func disconnect() {
        connectionRevision += 1
        stopObserving()
        connected = false
        UserDefaults.standard.removeObject(forKey: "readPulse")
        clear(String(localized: "Disconnected."))
    }

    private func clear(_ message: String) {
        value = nil
        time = nil
        status = message
    }

    #if ENABLE_HEALTH
    private let store = HKHealthStore()
    private let heartRate = HKQuantityType(.heartRate)
    private let maxAge: TimeInterval = 2 * 60 * 60
    private let emptyMessage = String(localized: "No readable heart rate in the last 2 hours. Check Health access.")
    private var observer: HKObserverQuery?
    private var readTask: Task<Void, Never>?
    private var periodic: Task<Void, Never>?
    private var expiration: Task<Void, Never>?
    private var readRevision = 0

    func connect() async -> Bool {
        guard !requesting else { return false }
        guard HKHealthStore.isHealthDataAvailable() else {
            status = String(localized: "Health is unavailable.")
            return false
        }
        let token = connectionRevision
        requesting = true
        defer { requesting = false }
        do {
            try await store.requestAuthorization(toShare: [], read: [heartRate])
            guard token == connectionRevision, !Task.isCancelled else { return false }
            UserDefaults.standard.set(true, forKey: "readPulse")
            status = String(localized: "Waiting for a recent heart rate.")
            connected = true
            // The view starts the observer when the dial is active again.
            return true
        } catch {
            guard token == connectionRevision, !Task.isCancelled else { return false }
            status = String(localized: "Could not request access. Check Health permissions.")
            return false
        }
    }
    #endif

    func observe(_ mode: HeartObservation) {
        #if ENABLE_HEALTH
        guard connected, mode != .off, HKHealthStore.isHealthDataAvailable() else {
            if observation != .off { stopObserving() }
            return
        }
        guard observation != mode else { return }
        observation = mode
        if let time, time.timeIntervalSinceNow <= -maxAge || time > Date() {
            clear(emptyMessage)
        }
        if observer == nil { subscribe() }
        if mode == .notifications {
            // Continue accepting notifications without a polling loop on a lowered wrist.
            periodic?.cancel()
            periodic = nil
            return
        }
        _ = updateReading()
        guard periodic == nil else { return }
        periodic = Task { @MainActor [weak self] in
            while !Task.isCancelled {
                do { try await Task.sleep(for: .seconds(5)) } catch { return }
                guard let self, self.connected, !Task.isCancelled, self.observation == .foreground else { return }
                if let current = self.readTask { await current.value }
                else { await self.updateReading().value }
            }
        }
        #endif
    }

    #if ENABLE_HEALTH
    private func subscribe() {
        // Do not set a fixed upper date here. Future samples must trigger a refresh.
        let query = HKObserverQuery(sampleType: heartRate, predicate: nil) { [weak self] query, done, error in
            Task { @MainActor [weak self] in
                defer { done() }
                guard let self, self.observer === query, self.connected else { return }
                if error != nil {
                    // A failed notification subscription need not stop foreground reads.
                    self.observer = nil
                    self.store.stop(query)
                    return
                }
                let read = self.updateReading()
                await read.value
            }
        }
        observer = query
        store.execute(query)
    }
    #endif

    func stopObserving() {
        observation = .off
        #if ENABLE_HEALTH
        readRevision += 1
        periodic?.cancel()
        periodic = nil
        if let query = observer {
            observer = nil
            store.stop(query)
        }
        readTask?.cancel()
        readTask = nil
        expiration?.cancel()
        expiration = nil
        #endif
    }

    #if ENABLE_HEALTH
    private func updateReading() -> Task<Void, Never> {
        readTask?.cancel()
        let task = Task { @MainActor [weak self] in
            guard let self, self.connected, !Task.isCancelled else { return }
            await self.refresh()
            if !Task.isCancelled { self.readTask = nil }
        }
        readTask = task
        return task
    }
    #endif

    func refresh() async {
        #if ENABLE_HEALTH
        guard connected, !Task.isCancelled else { return }
        readRevision += 1
        let token = readRevision
        let now = Date()
        let range = HKQuery.predicateForSamples(withStart: now.addingTimeInterval(-maxAge),
                                                end: now, options: [.strictStartDate, .strictEndDate])
        let query = HKSampleQueryDescriptor(
            predicates: [.quantitySample(type: heartRate, predicate: range)],
            sortDescriptors: [SortDescriptor(\.endDate, order: .reverse)], limit: 1
        )
        do {
            let sample = try await query.result(for: store).first
            guard token == readRevision, connected, !Task.isCancelled else { return }
            guard let sample,
                  let bpm = Int(exactly: sample.quantity.doubleValue(for: HKUnit.count().unitDivided(by: .minute())).rounded()),
                  bpm > 0, sample.endDate.timeIntervalSinceNow > -maxAge else {
                expiration?.cancel()
                expiration = nil
                if value != nil || status != emptyMessage { clear(emptyMessage) }
                return
            }
            if time == sample.endDate && value == bpm && expiration != nil { return }
            expiration?.cancel()
            value = bpm
            time = sample.endDate
            status = String(format: String(localized: "Measured %@"), sample.endDate.formatted(date: .omitted, time: .standard))
            // If no new records arrive, the last sample still expires on time.
            let end = sample.endDate
            let delay = max(0, end.addingTimeInterval(maxAge).timeIntervalSinceNow)
            expiration = Task { @MainActor [weak self] in
                do { try await Task.sleep(for: .seconds(delay)) } catch { return }
                guard let self, self.connected, self.time == end, !Task.isCancelled else { return }
                self.clear(self.emptyMessage)
            }
        } catch {
            guard token == readRevision, connected, !Task.isCancelled else { return }
            expiration?.cancel()
            expiration = nil
            clear(String(localized: "Unable to read. Unlock your watch and retry."))
        }
        #endif
    }
}
