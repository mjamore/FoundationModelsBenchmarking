import SwiftUI

struct DetailHeaderView: View {
    @ObservedObject var viewModel: BenchmarkViewModel

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 16) {
                Button(action: viewModel.startBenchmark) {
                    HStack(spacing: 8) {
                        if viewModel.isRunning {
                            ProgressView()
                                .controlSize(.small)
                        }
                        Text(viewModel.isRunning ? "Running Benchmark Suite" : "Run Benchmark Suite")
                    }
                }
                .buttonStyle(.borderedProminent)
                .tint(AppTheme.accent)
                .disabled(viewModel.isRunning)

                if viewModel.isRunning {
                    Button(action: viewModel.stopBenchmark) {
                        Label("Stop", systemImage: "stop.fill")
                    }
                    .buttonStyle(.bordered)
                    .tint(.red)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(viewModel.statusMessage)
                        .font(.system(.callout, design: .rounded))
                    if let test = viewModel.currentTestName {
                        Text("Current test: \(test)")
                            .font(.system(.caption, design: .monospaced))
                            .foregroundStyle(.secondary)
                    }
                }
                Spacer()
            }

            Text(viewModel.typicalRunDurationText)
                .font(.system(.caption, design: .rounded))
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 24)
        .padding(.vertical, 16)
        .background(AppTheme.cardBackground)
    }
}
