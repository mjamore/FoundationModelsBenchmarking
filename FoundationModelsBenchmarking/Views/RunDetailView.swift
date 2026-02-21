import SwiftUI

struct RunDetailView: View {
    let run: BenchmarkRun
    @ObservedObject var monitor: SystemMonitor

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BenchmarkCard(title: "Run Summary") {
                    summaryView
                }

                BenchmarkCard(title: "System Configuration") {
                    SystemInfoView(system: run.system)
                }

                if !combinedSamples.isEmpty {
                    BenchmarkCard(title: "Resource Timeline") {
                        ResourceTimelineView(samples: combinedSamples)
                    }
                }

                BenchmarkCard(title: "Test Results") {
                    VStack(alignment: .leading, spacing: 16) {
                        ForEach(run.results) { result in
                            ResultCard(result: result)
                        }
                    }
                }
            }
            .padding(24)
        }
    }

    private var combinedSamples: [ResourceSample] {
        guard let last = run.resourceSamples.last else {
            return monitor.samples
        }
        let liveSamples = monitor.samples.filter { $0.timestamp > last.timestamp }
        return run.resourceSamples + liveSamples
    }

    private var summaryView: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Suite")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(run.suiteName)
            }
            HStack {
                Text("Started")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(AppFormatters.runDate.string(from: run.startedAt))
            }
            HStack {
                Text("Duration")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(AppFormatters.duration(run.durationSeconds))
            }
            HStack {
                Text("Avg tok/s")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text(String(format: "%.2f", run.averageTokensPerSecond))
            }
            HStack {
                Text("Tests")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                Text("\(run.results.count)")
            }
        }
        .font(.system(.body, design: .rounded))
    }
}

private struct ResultCard: View {
    let result: BenchmarkResult
    @State private var isExpanded: Bool = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            header
            if isExpanded {
                VStack(alignment: .leading, spacing: 12) {
                    if let error = result.errorMessage {
                        Text("Error: \(error)")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.red)
                    }

                    metricsGrid

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Prompt")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Text(result.prompt)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Instructions")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                        Text(result.instructions)
                    }

                    VStack(alignment: .leading, spacing: 6) {
                        Text("Response")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                        ScrollView {
                            Text(result.outputText)
                                .font(.system(.body, design: .monospaced))
                                .frame(maxWidth: .infinity, alignment: .leading)
                                .textSelection(.enabled)
                                .padding(8)
                                .background(AppTheme.cardBackground)
                                .clipShape(RoundedRectangle(cornerRadius: 8))
                        }
                        .frame(maxHeight: 220)
                    }
                }
            }
        }
        .padding(12)
        .background(Color.white.opacity(0.04))
        .clipShape(RoundedRectangle(cornerRadius: 12))
        .contentShape(Rectangle())
        .onTapGesture {
            withAnimation(.easeInOut(duration: 0.2)) {
                isExpanded.toggle()
            }
        }
    }

    private var header: some View {
        HStack {
            Image(systemName: isExpanded ? "chevron.down" : "chevron.right")
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.secondary)
            VStack(alignment: .leading, spacing: 4) {
                Text(result.testName)
                    .font(.system(.headline, design: .rounded))
                Text("\(String(format: "%.2f", result.tokensPerSecond)) tok/s • \(String(format: "%.0f", result.charsPerSecond)) chars/s")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
            }
            Spacer()
            Text(AppFormatters.duration(result.durationSeconds))
                .font(.system(.caption, design: .monospaced))
                .foregroundStyle(.secondary)
        }
    }

    private var metricsGrid: some View {
        Grid(alignment: .leading, horizontalSpacing: 24, verticalSpacing: 6) {
            GridRow {
                metricLabel("Model")
                Text(result.modelLabel)
            }
            GridRow {
                metricLabel("Time to 1st token")
                Text(result.timeToFirstTokenSeconds.map { AppFormatters.duration($0) } ?? "n/a")
            }
            GridRow {
                metricLabel("Duration")
                Text(AppFormatters.duration(result.durationSeconds))
            }
            GridRow {
                metricLabel("Estimated tokens")
                Text("\(result.estimatedTokens)")
            }
            GridRow {
                metricLabel("Chars")
                Text("\(result.outputCharCount)")
            }
        }
        .font(.system(.body, design: .rounded))
    }

    private func metricLabel(_ text: String) -> some View {
        Text(text)
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(.secondary)
    }
}
