import Foundation

struct ScanRecord: Codable, Identifiable {
    var id: UUID = UUID()
    let date: Date
    let reclaimableBytes: Int64
    let totalCategories: Int
}

@MainActor
final class ScanHistoryStore: ObservableObject {
    static let shared = ScanHistoryStore()
    private let key = "lega.scan.history"

    @Published private(set) var records: [ScanRecord] = []

    init() {
        load()
    }

    private func load() {
        guard let data = UserDefaults.standard.data(forKey: key),
              let decoded = try? JSONDecoder().decode([ScanRecord].self, from: data) else {
            return
        }
        records = decoded
    }

    func record(_ scan: ScanResult) {
        let reclaimable = scan.cleanup.values.flatMap { $0 }.reduce(0) { $0 + $1.bytes }
        let categoriesCount = scan.cleanup.filter { !$0.value.isEmpty }.count
        
        let newRecord = ScanRecord(date: Date(), reclaimableBytes: reclaimable, totalCategories: categoriesCount)
        records.append(newRecord)
        
        // Keep max 7 records
        if records.count > 7 {
            records.removeFirst(records.count - 7)
        }

        if let encoded = try? JSONEncoder().encode(records) {
            UserDefaults.standard.set(encoded, forKey: key)
        }
    }

    func sparklinePoints() -> [Int64] {
        records.map(\.reclaimableBytes)
    }

    func clear() {
        records.removeAll()
        UserDefaults.standard.removeObject(forKey: key)
    }
}
