import Foundation
import Combine

final class SystemMonitor: ObservableObject {
    @Published private(set) var samples: [ResourceSample] = []

    var sampleHandler: ((ResourceSample) -> Void)?
    var maxSamples: Int = 120

    private var timer: Timer?
    private var previousCPUTicks: [UInt64]?

    func start(interval: TimeInterval = 1.0) {
        stop()
        timer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            self?.captureSample()
        }
        timer?.tolerance = interval * 0.15
        captureSample()
    }

    func stop() {
        timer?.invalidate()
        timer = nil
    }

    private func captureSample() {
        let cpuUsage = currentCPUUsage()
        let memory = currentMemoryUsage()
        let gpuUsage = currentGPUUsage()
        let thermalState = currentThermalStateLabel()
        let temperatureC = currentTemperatureC()
        let sample = ResourceSample(
            timestamp: Date(),
            cpuUsage: cpuUsage,
            gpuUsage: gpuUsage,
            thermalState: thermalState,
            temperatureC: temperatureC,
            memoryUsedBytes: memory.usedBytes,
            memoryFreeBytes: memory.freeBytes
        )

        samples.append(sample)
        if samples.count > maxSamples {
            samples.removeFirst(samples.count - maxSamples)
        }
        sampleHandler?(sample)
    }

    private func currentCPUUsage() -> Double {
        var count = mach_msg_type_number_t(MemoryLayout<host_cpu_load_info_data_t>.size / MemoryLayout<integer_t>.size)
        var cpuInfo = host_cpu_load_info_data_t()
        let result = withUnsafeMutablePointer(to: &cpuInfo) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_CPU_LOAD_INFO, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return 0 }

        let ticks: [UInt64] = [
            UInt64(cpuInfo.cpu_ticks.0),
            UInt64(cpuInfo.cpu_ticks.1),
            UInt64(cpuInfo.cpu_ticks.2),
            UInt64(cpuInfo.cpu_ticks.3)
        ]

        guard let previous = previousCPUTicks else {
            previousCPUTicks = ticks
            return 0
        }

        let deltas = zip(ticks, previous).map { max(0, $0 - $1) }
        previousCPUTicks = ticks

        let total = deltas.reduce(0, +)
        guard total > 0 else { return 0 }
        let idle = deltas[Int(CPU_STATE_IDLE)]
        let used = total - idle
        return Double(used) / Double(total)
    }

    private func currentMemoryUsage() -> (usedBytes: UInt64, freeBytes: UInt64) {
        var count = mach_msg_type_number_t(MemoryLayout<vm_statistics64_data_t>.size / MemoryLayout<integer_t>.size)
        var vmStats = vm_statistics64_data_t()
        let result = withUnsafeMutablePointer(to: &vmStats) { pointer in
            pointer.withMemoryRebound(to: integer_t.self, capacity: Int(count)) { rebound in
                host_statistics64(mach_host_self(), HOST_VM_INFO64, rebound, &count)
            }
        }
        guard result == KERN_SUCCESS else { return (0, 0) }

        let pageSize = UInt64(vm_kernel_page_size)
        let active = UInt64(vmStats.active_count)
        let inactive = UInt64(vmStats.inactive_count)
        let wired = UInt64(vmStats.wire_count)
        let compressed = UInt64(vmStats.compressor_page_count)
        let free = UInt64(vmStats.free_count)
        let speculative = UInt64(vmStats.speculative_count)

        let usedBytes = (active + inactive + wired + compressed) * pageSize
        let freeBytes = (free + speculative) * pageSize
        return (usedBytes, freeBytes)
    }

    private func currentGPUUsage() -> Double? {
        GPUUtilizationReader.currentUsage()
    }

    private func currentThermalStateLabel() -> String {
        switch ProcessInfo.processInfo.thermalState {
        case .nominal:
            return "Nominal"
        case .fair:
            return "Fair"
        case .serious:
            return "Serious"
        case .critical:
            return "Critical"
        @unknown default:
            return "Unknown"
        }
    }

    private func currentTemperatureC() -> Double? {
        SMCReader.shared.readTemperatureC()
    }
}
