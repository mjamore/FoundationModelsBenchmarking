import Foundation
import Combine
import FoundationModels

@MainActor
final class BenchmarkViewModel: ObservableObject {
    @Published private(set) var runs: [BenchmarkRun]
    @Published var selectedRunID: UUID?
    @Published var isRunning: Bool = false
    @Published var statusMessage: String = "Idle"
    @Published var currentTestName: String?
    @Published var currentOutputPreview: String = ""

    let systemInfo: SystemConfiguration
    let monitor: SystemMonitor
    let suite: BenchmarkSuite
    let modelSpecs: [BenchmarkModelSpec]

    private let store: RunStore
    private var runSamples: [ResourceSample] = []
    private var runTask: Task<Void, Never>?

    init(suite: BenchmarkSuite = .default) {
        self.suite = suite
        self.store = RunStore()
        self.systemInfo = SystemProfiler.current()
        self.monitor = SystemMonitor()
        self.modelSpecs = BenchmarkModelSpec.all
        self.runs = store.load().sorted { $0.startedAt > $1.startedAt }
        self.selectedRunID = nil

        monitor.sampleHandler = { [weak self] sample in
            guard let self else { return }
            if self.isRunning {
                self.runSamples.append(sample)
            }
        }
        monitor.start()
    }

    var selectedRun: BenchmarkRun? {
        guard let selectedRunID else { return nil }
        return runs.first { $0.id == selectedRunID }
    }

    var typicalRunDurationText: String {
        if runs.isEmpty {
            return "Typical runtime: 2-4 minutes depending on hardware."
        }
        let avg = runs.map(\.durationSeconds).reduce(0, +) / Double(max(runs.count, 1))
        return "Typical runtime: ~\(AppFormatters.duration(avg)) based on previous runs."
    }

    func startBenchmark() {
        guard !isRunning else { return }
        runTask?.cancel()
        runTask = Task { await runSuite() }
    }

    func stopBenchmark() {
        guard isRunning else { return }
        statusMessage = "Cancelling benchmark..."
        runTask?.cancel()
    }

    private func runSuite() async {
        isRunning = true
        statusMessage = "Checking model availability..."
        currentTestName = nil
        currentOutputPreview = ""
        runSamples.removeAll()

        let baseModel = SystemLanguageModel.default
        switch baseModel.availability {
        case .available:
            break
        case .unavailable(let reason):
            statusMessage = availabilityMessage(for: reason)
            isRunning = false
            return
        }

        statusMessage = "Prewarming model..."
        for spec in modelSpecs {
            let warmupSession = LanguageModelSession(model: spec.makeModel())
            warmupSession.prewarm()
        }

        var results: [BenchmarkResult] = []
        let runStart = Date()

        for spec in modelSpecs {
            for test in suite.tests {
                if Task.isCancelled { break }
                currentTestName = "\(test.name) • \(spec.label)"
                statusMessage = "Running \(test.name) on \(spec.label)..."

                let result = await runTest(test, modelSpec: spec)
                results.append(result)
            }
        }

        let runEnd = Date()
        let run = BenchmarkRun(
            suiteName: suite.name,
            startedAt: runStart,
            endedAt: runEnd,
            system: systemInfo,
            results: results,
            resourceSamples: runSamples
        )

        runs.insert(run, at: 0)
        store.save(runs)
        selectedRunID = run.id

        statusMessage = Task.isCancelled ? "Benchmark cancelled" : "Benchmark completed"
        currentTestName = nil
        isRunning = false
    }

    private func runTest(_ test: BenchmarkTest, modelSpec: BenchmarkModelSpec) async -> BenchmarkResult {
        let start = Date()
        var firstToken: Double?
        var outputText = ""
        var errorMessage: String?
        var modelLabel = modelSpec.label

        let prompt = makePrompt(for: test)
        do {
            let session = LanguageModelSession(model: modelSpec.makeModel(), instructions: test.instructions)
            let output = try await streamResponse(session: session, prompt: prompt, startedAt: start, maxTokens: maxResponseTokens(for: test))
            firstToken = output.firstToken
            outputText = output.text
        } catch let error as LanguageModelSession.GenerationError {
            switch error {
            case .guardrailViolation:
                do {
                    let fallbackSession = LanguageModelSession(model: modelSpec.makeModel(guardrails: .permissiveContentTransformations), instructions: test.instructions)
                    let output = try await streamResponse(session: fallbackSession, prompt: prompt, startedAt: start, maxTokens: maxResponseTokens(for: test))
                    firstToken = output.firstToken
                    outputText = output.text
                    modelLabel = "\(modelSpec.label) (permissive guardrails)"
                } catch {
                    errorMessage = error.localizedDescription
                }
            default:
                errorMessage = error.localizedDescription
            }
        } catch {
            errorMessage = error.localizedDescription
        }

        let end = Date()
        let duration = max(0.001, end.timeIntervalSince(start))
        let charCount = outputText.count
        let estimatedTokens = estimateTokens(for: outputText)
        let tokensPerSecond = Double(estimatedTokens) / duration
        let charsPerSecond = Double(charCount) / duration

        return BenchmarkResult(
            testId: test.id,
            testName: test.name,
            modelLabel: modelLabel,
            prompt: test.prompt,
            instructions: test.instructions,
            startedAt: start,
            endedAt: end,
            durationSeconds: duration,
            timeToFirstTokenSeconds: firstToken,
            outputText: outputText,
            outputCharCount: charCount,
            estimatedTokens: estimatedTokens,
            tokensPerSecond: tokensPerSecond,
            charsPerSecond: charsPerSecond,
            errorMessage: errorMessage
        )
    }

    private func streamResponse(session: LanguageModelSession, prompt: Prompt, startedAt: Date, maxTokens: Int) async throws -> (text: String, firstToken: Double?) {
        var outputText = ""
        var firstToken: Double?

        let stream = session.streamResponse(
            to: prompt,
            options: GenerationOptions(sampling: .greedy, maximumResponseTokens: maxTokens)
        )
        for try await partial in stream {
            let partialText = partial.content
            if firstToken == nil, !partialText.isEmpty {
                firstToken = Date().timeIntervalSince(startedAt)
            }
            outputText = partialText
            currentOutputPreview = partialText
        }

        return (outputText, firstToken)
    }

    private func maxResponseTokens(for test: BenchmarkTest) -> Int {
        // Rough ceiling to prevent context overflow; tune if needed.
        let base = max(96, test.targetWordCount * 3)
        return min(800, base)
    }

    private func makePrompt(for test: BenchmarkTest) -> Prompt {
        Prompt {
            test.prompt
            "Target length: about \(test.targetWordCount) words."
        }
    }

    private func estimateTokens(for text: String) -> Int {
        guard !text.isEmpty else { return 0 }
        return max(1, Int(Double(text.count) / 4.0))
    }

    private func availabilityMessage(for reason: SystemLanguageModel.Availability.UnavailableReason) -> String {
        switch reason {
        case .deviceNotEligible:
            return "Apple Intelligence is not available on this device."
        case .appleIntelligenceNotEnabled:
            return "Apple Intelligence is available but not enabled."
        case .modelNotReady:
            return "The model is still downloading or warming up."
        @unknown default:
            return "Model unavailable."
        }
    }
}
