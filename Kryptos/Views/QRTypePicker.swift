import SwiftUI

struct QRTypePicker: View {
    let selected: QRPayloadType
    let onSelect: (QRPayloadType) -> Void

    var body: some View {
        LazyVGrid(columns: [GridItem(.adaptive(minimum: 100), spacing: 8)], spacing: 8) {
            ForEach(QRPayloadType.allCases) { type in
                let isSelected = selected == type
                Button {
                    onSelect(type)
                } label: {
                    HStack(spacing: 6) {
                        Image(systemName: type.symbol)
                            .font(.system(size: 12, weight: .semibold))
                        Text(type.label)
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 10)
                    .padding(.horizontal, 8)
                    .background(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                            .fill(isSelected ? Theme.accent.opacity(0.2) : Theme.surfaceSunken)
                    )
                    .overlay(
                        RoundedRectangle(cornerRadius: Theme.radiusSmall, style: .continuous)
                            .stroke(isSelected ? Theme.accent.opacity(0.65) : Theme.stroke, lineWidth: 1)
                    )
                }
                .buttonStyle(PressableButtonStyle(amount: 0.95))
                .foregroundStyle(isSelected ? Theme.accent : Theme.textSecondary)
                .accessibilityAddTraits(isSelected ? [.isSelected] : [])
            }
        }
        .padding(.vertical, 2)
    }
}
