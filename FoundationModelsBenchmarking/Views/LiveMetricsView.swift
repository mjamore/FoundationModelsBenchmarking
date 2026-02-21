import SwiftUI
import Charts

struct LiveMetricsView: View {
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        MetricsGridView(title: "Live System Load", samples: monitor.samples)
    }
}

struct ResourceTimelineView: View {
    let samples: [ResourceSample]

    var body: some View {
        MetricsGridView(title: "Resource Timeline", samples: samples)
    }
}

private struct MetricsGridView: View {
    let title: String
    let samples: [ResourceSample]

    private let gridColumns = [
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16),
        GridItem(.flexible(), spacing: 16)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            HStack {
                Text(title)
                    .font(.system(.headline, design: .rounded))
                Spacer()
                if let latest = samples.last {
                    Text(summaryText(for: latest))
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                } else {
                    Text("Sampling…")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(columns: gridColumns, spacing: 16) {
                metricPanel(title: "CPU Usage (%)") {
                    Chart(samples) { sample in
                        LineMark(
                            x: .value("Time", sample.timestamp),
                            y: .value("CPU", sample.cpuPercent)
                        )
                        .foregroundStyle(AppTheme.accent)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                    .chartYScale(domain: 0...100)
                    .chartXAxis(.hidden)
                    .frame(height: 120)
                }

                metricPanel(title: "GPU Usage (%)") {
                    if samples.contains(where: { $0.gpuPercent != nil }) {
                        Chart(samples.compactMap { sample -> (Date, Double)? in
                            guard let value = sample.gpuPercent else { return nil }
                            return (sample.timestamp, value)
                        }, id: \.0) { entry in
                            LineMark(
                                x: .value("Time", entry.0),
                                y: .value("GPU", entry.1)
                            )
                            .foregroundStyle(.cyan)
                            .interpolationMethod(.catmullRom)
                            .lineStyle(StrokeStyle(lineWidth: 2))
                        }
                        .chartYScale(domain: 0...100)
                        .chartXAxis(.hidden)
                        .frame(height: 120)
                    } else {
                        placeholder("GPU data unavailable")
                    }
                }

                metricPanel(title: "Memory Used (GB)") {
                    Chart(samples) { sample in
                        LineMark(
                            x: .value("Time", sample.timestamp),
                            y: .value("Memory", memoryGB(sample.memoryUsedBytes))
                        )
                        .foregroundStyle(AppTheme.highlight)
                        .interpolationMethod(.catmullRom)
                        .lineStyle(StrokeStyle(lineWidth: 2))
                    }
                    .chartYScale(domain: 0...memoryChartMax())
                    .chartXAxis {
                        AxisMarks(values: .stride(by: .second, count: 15)) { _ in
                            AxisGridLine()
                                .foregroundStyle(.white.opacity(0.08))
                            AxisValueLabel(format: .dateTime.minute().second(), centered: true)
                                .foregroundStyle(.secondary)
                        }
                    }
                    .frame(height: 120)
                }
            }
        }
    }

    private func metricPanel<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(title)
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
            content()
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
    }

    private func placeholder(_ text: String) -> some View {
        ZStack {
            RoundedRectangle(cornerRadius: 10)
                .fill(Color.white.opacity(0.03))
            Text(text)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .frame(height: 120)
    }

    private func summaryText(for sample: ResourceSample) -> String {
        let cpu = "CPU \(String(format: "%.0f%%", sample.cpuPercent))"
        let gpu = sample.gpuPercent.map { "GPU \(String(format: "%.0f%%", $0))" } ?? "GPU n/a"
        let thermal = sample.thermalState.map { "Thermal \($0)" } ?? "Thermal n/a"
        let mem = "Mem \(AppFormatters.bytes(sample.memoryUsedBytes))"
        return [cpu, gpu, thermal, mem].joined(separator: "  •  ")
    }

    private func memoryGB(_ bytes: UInt64) -> Double {
        Double(bytes) / 1_073_741_824.0
    }

    private func memoryChartMax() -> Double {
        let maxGB = samples.map { memoryGB($0.memoryUsedBytes) }.max() ?? 0
        return max(4, ceil(maxGB / 2) * 2)
    }

}
