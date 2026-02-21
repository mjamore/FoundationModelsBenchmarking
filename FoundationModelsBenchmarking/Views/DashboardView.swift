import SwiftUI

struct DashboardView: View {
    @ObservedObject var viewModel: BenchmarkViewModel

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                BenchmarkCard(title: "System Configuration") {
                    SystemInfoView(system: viewModel.systemInfo)
                }
                BenchmarkCard(title: "Live Monitor") {
                    LiveMetricsView(monitor: viewModel.monitor)
                }
                BenchmarkCard(title: "Benchmark Suite") {
                    SuiteView(suite: viewModel.suite)
                }
            }
            .padding(24)
        }
    }
}

private struct SuiteView: View {
    let suite: BenchmarkSuite

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(suite.name)
                .font(.system(.headline, design: .rounded))

            ForEach(suite.tests) { test in
                HStack(alignment: .top, spacing: 12) {
                    Image(systemName: "checkmark.seal")
                        .foregroundStyle(AppTheme.accent)
                    VStack(alignment: .leading, spacing: 4) {
                        Text(test.name)
                            .font(.system(.body, design: .rounded))
                        Text("Target: \(test.targetWordCount) words")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }
            }
        }
    }
}
