import Foundation

struct BenchmarkTest: Identifiable, Codable, Hashable {
    var id: UUID
    var name: String
    var prompt: String
    var instructions: String
    var targetWordCount: Int
    var mode: BenchmarkMode

    init(id: UUID = UUID(), name: String, prompt: String, instructions: String, targetWordCount: Int, mode: BenchmarkMode) {
        self.id = id
        self.name = name
        self.prompt = prompt
        self.instructions = instructions
        self.targetWordCount = targetWordCount
        self.mode = mode
    }
}

enum BenchmarkMode: String, Codable, Hashable {
    case structured
}

struct BenchmarkResult: Identifiable, Codable, Hashable {
    var id: UUID
    var testId: UUID
    var testName: String
    var modelLabel: String
    var prompt: String
    var instructions: String
    var startedAt: Date
    var endedAt: Date
    var durationSeconds: Double
    var timeToFirstTokenSeconds: Double?
    var outputText: String
    var outputCharCount: Int
    var estimatedTokens: Int
    var tokensPerSecond: Double
    var charsPerSecond: Double
    var errorMessage: String?

    init(
        id: UUID = UUID(),
        testId: UUID,
        testName: String,
        modelLabel: String,
        prompt: String,
        instructions: String,
        startedAt: Date,
        endedAt: Date,
        durationSeconds: Double,
        timeToFirstTokenSeconds: Double?,
        outputText: String,
        outputCharCount: Int,
        estimatedTokens: Int,
        tokensPerSecond: Double,
        charsPerSecond: Double,
        errorMessage: String? = nil
    ) {
        self.id = id
        self.testId = testId
        self.testName = testName
        self.modelLabel = modelLabel
        self.prompt = prompt
        self.instructions = instructions
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.durationSeconds = durationSeconds
        self.timeToFirstTokenSeconds = timeToFirstTokenSeconds
        self.outputText = outputText
        self.outputCharCount = outputCharCount
        self.estimatedTokens = estimatedTokens
        self.tokensPerSecond = tokensPerSecond
        self.charsPerSecond = charsPerSecond
        self.errorMessage = errorMessage
    }
}

struct BenchmarkRun: Identifiable, Codable, Hashable {
    var id: UUID
    var suiteName: String
    var startedAt: Date
    var endedAt: Date
    var system: SystemConfiguration
    var results: [BenchmarkResult]
    var resourceSamples: [ResourceSample]

    init(
        id: UUID = UUID(),
        suiteName: String,
        startedAt: Date,
        endedAt: Date,
        system: SystemConfiguration,
        results: [BenchmarkResult],
        resourceSamples: [ResourceSample]
    ) {
        self.id = id
        self.suiteName = suiteName
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.system = system
        self.results = results
        self.resourceSamples = resourceSamples
    }

    var durationSeconds: Double {
        max(0, endedAt.timeIntervalSince(startedAt))
    }

    var averageTokensPerSecond: Double {
        let totals = results.reduce((tokens: 0.0, seconds: 0.0)) { partial, result in
            (partial.tokens + Double(result.estimatedTokens), partial.seconds + result.durationSeconds)
        }
        guard totals.seconds > 0 else { return 0 }
        return totals.tokens / totals.seconds
    }
}

struct ResourceSample: Identifiable, Codable, Hashable {
    var id: UUID
    var timestamp: Date
    var cpuUsage: Double
    var gpuUsage: Double?
    var thermalState: String?
    var temperatureC: Double?
    var memoryUsedBytes: UInt64
    var memoryFreeBytes: UInt64

    init(
        id: UUID = UUID(),
        timestamp: Date,
        cpuUsage: Double,
        gpuUsage: Double? = nil,
        thermalState: String? = nil,
        temperatureC: Double? = nil,
        memoryUsedBytes: UInt64,
        memoryFreeBytes: UInt64
    ) {
        self.id = id
        self.timestamp = timestamp
        self.cpuUsage = cpuUsage
        self.gpuUsage = gpuUsage
        self.thermalState = thermalState
        self.temperatureC = temperatureC
        self.memoryUsedBytes = memoryUsedBytes
        self.memoryFreeBytes = memoryFreeBytes
    }

    var cpuPercent: Double {
        cpuUsage * 100
    }

    var gpuPercent: Double? {
        gpuUsage.map { $0 * 100 }
    }
}

struct SystemConfiguration: Codable, Hashable {
    var chipName: String
    var modelIdentifier: String
    var cpuCores: Int
    var memoryBytes: UInt64
    var osVersion: String
    var gpuNames: [String]
    var storageBytes: UInt64?
}

struct BenchmarkSuite: Codable, Hashable {
    var name: String
    var tests: [BenchmarkTest]

    static let `default` = BenchmarkSuite(
        name: "Core Model Performance",
        tests: [
            BenchmarkTest(
                name: "Quick Technical Answer",
                prompt: "Explain what a mutex is and when you would use one in a multithreaded program.",
                instructions: "Keep the tone concise and practical. Include one short example scenario.",
                targetWordCount: 120,
                mode: .structured
            ),
            BenchmarkTest(
                name: "Long-Form Explanation",
                prompt: "Explain the difference between processes and threads for a software engineer new to systems programming.",
                instructions: "Use clear, accessible language. Include a brief analogy and 3 bullet points of key takeaways.",
                targetWordCount: 320,
                mode: .structured
            ),
            BenchmarkTest(
                name: "Structured Planning",
                prompt: "Create a step-by-step plan to profile a macOS app for CPU and memory regressions over time.",
                instructions: "Provide numbered steps and a final checklist summary.",
                targetWordCount: 200,
                mode: .structured
            )
        ]
    )
}
