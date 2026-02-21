import Foundation
import FoundationModels

@Generable
struct BenchmarkResponse {
    @Guide(description: "A short, descriptive title (5-8 words).")
    var title: String

    @Guide(description: "A 2-3 sentence summary of the response.")
    var summary: String

    @Guide(description: "The main response body. Use complete sentences and include any requested bullets.")
    var body: String
}

extension BenchmarkResponse {
    var formattedText: String {
        var sections: [String] = []
        sections.append(title)
        sections.append(summary)
        sections.append(body)
        return sections.joined(separator: "\n\n")
    }
}

extension BenchmarkResponse.PartiallyGenerated {
    var formattedText: String {
        var sections: [String] = []
        if let title { sections.append(title) }
        if let summary { sections.append(summary) }
        if let body { sections.append(body) }
        return sections.joined(separator: "\n\n")
    }

    var hasContent: Bool {
        if let title, !title.isEmpty { return true }
        if let summary, !summary.isEmpty { return true }
        if let body, !body.isEmpty { return true }
        return false
    }
}
