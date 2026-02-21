import Foundation
import Metal

struct SystemProfiler {
    static func current() -> SystemConfiguration {
        let chip = sysctlString("machdep.cpu.brand_string") ?? sysctlString("hw.model") ?? "Unknown Chip"
        let model = sysctlString("hw.model") ?? "Unknown Model"
        let osVersion = ProcessInfo.processInfo.operatingSystemVersionString
        let memory = ProcessInfo.processInfo.physicalMemory
        let cpuCores = ProcessInfo.processInfo.processorCount
        let gpuNames = MTLCopyAllDevices().map { $0.name }.sorted()
        let storage = volumeTotalCapacity()

        return SystemConfiguration(
            chipName: chip,
            modelIdentifier: model,
            cpuCores: cpuCores,
            memoryBytes: memory,
            osVersion: osVersion,
            gpuNames: gpuNames,
            storageBytes: storage
        )
    }

    private static func volumeTotalCapacity() -> UInt64? {
        let url = URL(fileURLWithPath: "/")
        guard let values = try? url.resourceValues(forKeys: [.volumeTotalCapacityKey]),
              let capacity = values.volumeTotalCapacity else {
            return nil
        }
        return UInt64(capacity)
    }

    private static func sysctlString(_ name: String) -> String? {
        var size: size_t = 0
        sysctlbyname(name, nil, &size, nil, 0)
        guard size > 0 else { return nil }
        var buffer = [CChar](repeating: 0, count: size)
        sysctlbyname(name, &buffer, &size, nil, 0)
        return String(cString: buffer)
    }
}
