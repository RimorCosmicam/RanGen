import SwiftUI

/// One slot: its name, what it rolled, how many options it draws from.
///
/// No box, no fill, no radius. The row is a word in Black; its state is
/// carried by brightness and by one accent when it is pinned.
struct SlotRow: View {
    let slot: Slot
    let rolledValue: String?
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 10) {
                    Text(slot.displayName)
                        .montPanelRow()
                        .textCase(.uppercase)
                        .foregroundStyle(Mont.white(MontWhite.primary))
                        .lineLimit(1)

                    if let badge = slot.source.badge {
                        MontChip(text: badge, on: slot.source == .generated)
                    }

                    Spacer(minLength: 8)

                    if slot.isPinned {
                        Text("Pinned")
                            .montStatus()
                            .textCase(.uppercase)
                            .foregroundStyle(Mont.live)
                    } else if !slot.options.isEmpty {
                        Text("\(slot.options.count)")
                            .montStatus()
                            .foregroundStyle(Mont.white(MontWhite.disabled))
                    }
                }

                // The detail line: prose, so not upper case, at 62%.
                Text(valueText)
                    .montDetail()
                    .foregroundStyle(valueTint)
                    .lineLimit(1)
            }
            .padding(.top, 7)
            .padding(.bottom, 7)
            .padding(.leading, Mont.padLeft)
            .padding(.trailing, Mont.padRight)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Mont.surface)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var valueText: String {
        if let pinned = slot.choice.pinnedValue { return pinned }
        if slot.options.isEmpty { return "No options yet — tap to add some" }
        return rolledValue ?? "Random"
    }

    private var valueTint: Color {
        if slot.isPinned { return Mont.live }
        return slot.options.isEmpty ? Mont.danger : Mont.white(MontWhite.detail)
    }
}
