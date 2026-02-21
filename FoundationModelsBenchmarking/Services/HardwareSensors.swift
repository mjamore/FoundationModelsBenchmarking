import Foundation
import IOKit

final class GPUUtilizationReader {
    static func currentUsage() -> Double? {
        var iterator: io_iterator_t = 0
        let matching = IOServiceMatching("IOAccelerator")
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return nil
        }
        defer { IOObjectRelease(iterator) }

        var values: [Double] = []

        var service: io_object_t = 0
        while true {
            service = IOIteratorNext(iterator)
            if service == 0 { break }
            defer { IOObjectRelease(service) }
            guard let cf = IORegistryEntryCreateCFProperty(service, "PerformanceStatistics" as CFString, kCFAllocatorDefault, 0)?.takeRetainedValue(),
                  let stats = cf as? [String: Any] else {
                continue
            }

            let candidates = [
                "GPU Utilization %",
                "Device Utilization %",
                "Renderer Utilization %",
                "Tiler Utilization %",
                "GPU Busy %",
                "GPU Core Utilization"
            ]

            for key in candidates {
                if let raw = stats[key], let value = doubleValue(raw) {
                    let normalized = normalize(value, key: key)
                    values.append(normalized)
                }
            }
        }

        guard !values.isEmpty else { return nil }
        let average = values.reduce(0, +) / Double(values.count)
        return min(1.0, max(0.0, average))
    }

    private static func doubleValue(_ value: Any) -> Double? {
        if let double = value as? Double { return double }
        if let int = value as? Int { return Double(int) }
        if let uint = value as? UInt { return Double(uint) }
        if let int64 = value as? Int64 { return Double(int64) }
        if let uint64 = value as? UInt64 { return Double(uint64) }
        if let number = value as? NSNumber { return number.doubleValue }
        return nil
    }

    private static func normalize(_ value: Double, key: String) -> Double {
        let normalized: Double
        if key.contains("%") {
            normalized = value / 100.0
        } else if value > 1.0 {
            normalized = value / 100.0
        } else {
            normalized = value
        }
        return min(1.0, max(0.0, normalized))
    }
}

final class SMCReader {
    static let shared = SMCReader()

    private var connection: io_connect_t = 0
    private var didDiscoverTemperatureKeys = false
    private var discoveredTemperatureKeys: [String] = []
    private var keyInfoCache: [String: SMCKeyInfo] = [:]

    private init() {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSMC"))
        guard service != 0 else { return }
        let result = IOServiceOpen(service, mach_task_self_, 0, &connection)
        IOObjectRelease(service)
        if result != KERN_SUCCESS {
            connection = 0
        }
    }

    deinit {
        if connection != 0 {
            IOServiceClose(connection)
        }
    }

    func readTemperatureC() -> Double? {
        let preferredKeys = [
            "TC0P", "TC0E", "TC0F", "TC0D", "TC0H", "TC0C",
            "TC1C", "TC2C", "TC3C", "TC4C",
            "Tp0P", "Tp0C", "Tb0T",
            "TG0P", "TG0D", "TG0H"
        ]
        if let value = averageTemperature(from: preferredKeys) {
            return value
        }

        if !didDiscoverTemperatureKeys {
            discoveredTemperatureKeys = discoverTemperatureKeys()
            didDiscoverTemperatureKeys = true
        }
        if let value = averageTemperature(from: discoveredTemperatureKeys) {
            return value
        }

        return nil
    }

    private func readTemperature(for key: String) -> Double? {
        guard let payload = readKey(key) else { return nil }
        return decodeTemperature(bytes: payload.bytes, dataType: payload.dataType)
    }

    private func averageTemperature(from keys: [String]) -> Double? {
        let values = keys.compactMap { readTemperature(for: $0) }.filter { $0 > 5 && $0 < 120 }
        guard !values.isEmpty else { return nil }
        return values.reduce(0, +) / Double(values.count)
    }

    private func readKey(_ key: String) -> (bytes: [UInt8], dataType: String)? {
        guard connection != 0 else { return nil }
        guard let keyInfo = readKeyInfo(key) else { return nil }

        var input = SMCKeyData_t()
        var output = SMCKeyData_t()

        input.key = keyToUInt32(key)
        input.keyInfo.dataSize = UInt32(keyInfo.dataSize)
        input.data8 = SMC_CMD_READ_BYTES

        var inputSize = MemoryLayout<SMCKeyData_t>.stride
        var outputSize = MemoryLayout<SMCKeyData_t>.stride
        let result = IOConnectCallStructMethod(
            connection,
            UInt32(KERNEL_INDEX_SMC),
            &input,
            inputSize,
            &output,
            &outputSize
        )
        guard result == KERN_SUCCESS else { return nil }

        let bytes = bytesArray(from: output.bytes)
        let count = min(keyInfo.dataSize, bytes.count)
        return (Array(bytes.prefix(count)), dataTypeString(keyInfo.dataType))
    }

    private func readKeyInfo(_ key: String) -> SMCKeyInfo? {
        if let cached = keyInfoCache[key] {
            return cached
        }

        var input = SMCKeyData_t()
        var output = SMCKeyData_t()

        input.key = keyToUInt32(key)
        input.data8 = SMC_CMD_READ_KEYINFO

        var inputSize = MemoryLayout<SMCKeyData_t>.stride
        var outputSize = MemoryLayout<SMCKeyData_t>.stride
        let result = IOConnectCallStructMethod(
            connection,
            UInt32(KERNEL_INDEX_SMC),
            &input,
            inputSize,
            &output,
            &outputSize
        )
        guard result == KERN_SUCCESS else { return nil }

        let info = SMCKeyInfo(dataSize: Int(output.keyInfo.dataSize), dataType: output.keyInfo.dataType)
        keyInfoCache[key] = info
        return info
    }

    private func decodeTemperature(bytes: [UInt8], dataType: String) -> Double? {
        switch dataType {
        case "sp78":
            guard bytes.count >= 2 else { return nil }
            let raw = UInt16(bytes[0]) << 8 | UInt16(bytes[1])
            let signed = Int16(bitPattern: raw)
            return Double(signed) / 256.0
        case "flt ":
            guard bytes.count >= 4 else { return nil }
            let raw = UInt32(bytes[0]) << 24 | UInt32(bytes[1]) << 16 | UInt32(bytes[2]) << 8 | UInt32(bytes[3])
            return Double(Float(bitPattern: raw))
        default:
            return nil
        }
    }

    private func discoverTemperatureKeys() -> [String] {
        guard let keyCount = readKeyCount(), keyCount > 0 else { return [] }
        var keys: [String] = []
        for index in 0..<keyCount {
            guard let keyName = readKeyName(at: index) else { continue }
            if keyName.hasPrefix("T") {
                keys.append(keyName)
            }
        }
        return keys
    }

    private func readKeyCount() -> Int? {
        guard let payload = readKey("#KEY") else { return nil }
        guard payload.bytes.count >= 4 else { return nil }
        let raw = UInt32(payload.bytes[0]) << 24 | UInt32(payload.bytes[1]) << 16 | UInt32(payload.bytes[2]) << 8 | UInt32(payload.bytes[3])
        return Int(raw)
    }

    private func readKeyName(at index: Int) -> String? {
        guard connection != 0 else { return nil }

        var input = SMCKeyData_t()
        var output = SMCKeyData_t()

        input.data8 = SMC_CMD_READ_INDEX
        input.data32 = UInt32(index)

        var inputSize = MemoryLayout<SMCKeyData_t>.stride
        var outputSize = MemoryLayout<SMCKeyData_t>.stride
        let result = IOConnectCallStructMethod(
            connection,
            UInt32(KERNEL_INDEX_SMC),
            &input,
            inputSize,
            &output,
            &outputSize
        )
        guard result == KERN_SUCCESS else { return nil }
        return dataTypeString(output.key)
    }

    private func keyToUInt32(_ key: String) -> UInt32 {
        var result: UInt32 = 0
        for char in key.utf8 {
            result = (result << 8) + UInt32(char)
        }
        return result
    }

    private func bytesArray(from bytes: SMCBytes) -> [UInt8] {
        withUnsafeBytes(of: bytes) { Array($0) }
    }

    private func dataTypeString(_ value: UInt32) -> String {
        let bytes: [UInt8] = [
            UInt8((value >> 24) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8(value & 0xFF)
        ]
        if let string = String(bytes: bytes, encoding: .ascii), !string.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return string
        }

        let littleBytes: [UInt8] = [
            UInt8(value & 0xFF),
            UInt8((value >> 8) & 0xFF),
            UInt8((value >> 16) & 0xFF),
            UInt8((value >> 24) & 0xFF)
        ]
        return String(bytes: littleBytes, encoding: .ascii) ?? ""
    }
}

private let KERNEL_INDEX_SMC = 2
private let SMC_CMD_READ_KEYINFO: UInt8 = 9
private let SMC_CMD_READ_BYTES: UInt8 = 5
private let SMC_CMD_READ_INDEX: UInt8 = 8

private struct SMCKeyInfo {
    let dataSize: Int
    let dataType: UInt32
}

private typealias SMCBytes = (
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8,
    UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8, UInt8
)

private struct SMCKeyData_vers_t {
    var major: UInt8 = 0
    var minor: UInt8 = 0
    var build: UInt8 = 0
    var reserved: UInt8 = 0
    var release: UInt16 = 0
}

private struct SMCKeyData_pLimitData_t {
    var version: UInt16 = 0
    var length: UInt16 = 0
    var cpuPLimit: UInt32 = 0
    var gpuPLimit: UInt32 = 0
    var memPLimit: UInt32 = 0
}

private struct SMCKeyData_keyInfo_t {
    var dataSize: UInt32 = 0
    var dataType: UInt32 = 0
    var dataAttributes: UInt8 = 0
}

private struct SMCKeyData_t {
    var key: UInt32 = 0
    var vers: SMCKeyData_vers_t = SMCKeyData_vers_t()
    var pLimitData: SMCKeyData_pLimitData_t = SMCKeyData_pLimitData_t()
    var keyInfo: SMCKeyData_keyInfo_t = SMCKeyData_keyInfo_t()
    var result: UInt8 = 0
    var status: UInt8 = 0
    var data8: UInt8 = 0
    var data32: UInt32 = 0
    var bytes: SMCBytes = (0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0, 0)
}
