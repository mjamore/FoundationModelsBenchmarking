import SwiftUI

struct SystemInfoView: View {
    let system: SystemConfiguration

    var body: some View {
        let items = systemItems()

        HStack(alignment: .top, spacing: 16) {
            ForEach(items, id: \.label) { item in
                VStack(alignment: .leading, spacing: 6) {
                    Text(item.label)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                    Text(item.value)
                        .font(.system(.headline, design: .rounded))
                        .foregroundStyle(.primary)
                        .lineLimit(1)
                        .minimumScaleFactor(0.8)
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(Color.white.opacity(0.04))
                .clipShape(RoundedRectangle(cornerRadius: 12))
            }
        }
    }

    private func systemItems() -> [(label: String, value: String)] {
        [
            ("Chip", system.chipName),
            ("CPU Cores", "\(system.cpuCores)"),
            ("Memory", AppFormatters.bytes(system.memoryBytes)),
            ("OS", system.osVersion)
        ]
    }
}
