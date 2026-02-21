import Foundation
import FoundationModels

struct BenchmarkModelSpec: Identifiable {
    enum Kind {
        case `default`
        case useCase(SystemLanguageModel.UseCase)
    }

    let id = UUID()
    let label: String
    let kind: Kind

    func makeModel(guardrails: SystemLanguageModel.Guardrails? = nil) -> SystemLanguageModel {
        let guardrailsToUse = guardrails ?? .default
        switch kind {
        case .default:
            if guardrails == nil {
                return .default
            }
            return SystemLanguageModel(useCase: .general, guardrails: guardrailsToUse)
        case .useCase(let useCase):
            return SystemLanguageModel(useCase: useCase, guardrails: guardrailsToUse)
        }
    }
}

extension BenchmarkModelSpec {
    static let all: [BenchmarkModelSpec] = [
        BenchmarkModelSpec(label: "SystemLanguageModel.default", kind: .default)
    ]
}
