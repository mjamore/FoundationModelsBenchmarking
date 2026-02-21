import SwiftUI

struct RunListView: View {
    let runs: [BenchmarkRun]
    @Binding var selection: UUID?

    var body: some View {
        Group {
            if runs.isEmpty {
                ContentUnavailableView("No Runs Yet", systemImage: "bolt.slash", description: Text("Run the benchmark suite to generate results."))
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
            } else {
                List(runs, selection: $selection) { run in
                    RunRow(run: run)
                        .tag(run.id)
                }
            }
        }
        .navigationTitle("Benchmark Runs")
        .background(Color.black.opacity(0.25))
    }
}

private struct RunRow: View {
    let run: BenchmarkRun

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(AppFormatters.runDate.string(from: run.startedAt))
                .font(.system(.headline, design: .rounded))
            HStack(spacing: 10) {
                Text("Duration \(AppFormatters.duration(run.durationSeconds))")
                Text("Avg \(String(format: "%.1f", run.averageTokensPerSecond)) tok/s")
            }
            .font(.system(.caption, design: .monospaced))
            .foregroundStyle(.secondary)
        }
        .padding(.vertical, 4)
    }
}
