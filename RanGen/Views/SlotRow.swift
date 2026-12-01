import SwiftUI

/// One slot in the compose screen's list: its name, what it rolled, and how
/// many options it's drawing from.
struct SlotRow: View {
    let slot: Slot
    let rolledValue: String?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: 12) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 6) {
                        Text(slot.displayName)
                            .font(.subheadline.weight(.semibold))
                            .lineLimit(1)
                        if let badge = slot.source.badge {
                            Pill(text: badge, tint: badgeTint)
                        }
                        if slot.isPinned {
                            Image(systemName: "pin.fill")
                                .font(.system(size: 9))
                                .foregroundStyle(Theme.accentWarm)
                        }
                    }
                    Text(valueText)
                        .font(.caption)
                        .foregroundStyle(valueTint)
                        .lineLimit(1)
                }
                Spacer(minLength: 8)
                if !slot.options.isEmpty {
                    Text("\(slot.options.count)")
                        .font(.caption2.monospacedDigit())
                        .foregroundStyle(.tertiary)
                }
                Image(systemName: "chevron.right")
                    .font(.caption2.weight(.semibold))
                    .foregroundStyle(.tertiary)
            }
            .padding(.horizontal, 14)
            .padding(.vertical, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Theme.surface, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
            .overlay(
                RoundedRectangle(cornerRadius: 14, style: .continuous)
                    .stroke(slot.isPinned ? Theme.accentWarm.opacity(0.4) : Theme.hairline, lineWidth: 1)
            )
        }
        .buttonStyle(.plain)
    }

    private var valueText: String {
        if let pinned = slot.choice.pinnedValue { return pinned }
        if slot.options.isEmpty { return "No options yet — tap to add some" }
        if let rolled = rolledValue { return rolled }
        return "Random"
    }

    private var valueTint: Color {
        if slot.isPinned { return Theme.accentWarm }
        return slot.options.isEmpty ? .orange : .secondary
    }

    private var badgeTint: Color {
        switch slot.source {
        case .generated: return Theme.accent
        case .inline: return .teal
        case .custom: return .green
        case .empty: return .orange
        case .catalog: return .secondary
        }
    }
}
