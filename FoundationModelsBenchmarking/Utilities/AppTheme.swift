import SwiftUI

enum AppTheme {
    static let background = LinearGradient(
        colors: [
            Color(red: 0.07, green: 0.09, blue: 0.12),
            Color(red: 0.12, green: 0.10, blue: 0.16),
            Color(red: 0.16, green: 0.12, blue: 0.12)
        ],
        startPoint: .topLeading,
        endPoint: .bottomTrailing
    )

    static let cardBackground = Color.white.opacity(0.06)
    static let accent = Color(red: 0.40, green: 0.85, blue: 0.70)
    static let highlight = Color(red: 0.96, green: 0.72, blue: 0.34)
}
