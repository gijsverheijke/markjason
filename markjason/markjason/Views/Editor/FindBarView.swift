import SwiftUI

struct FindBarView: View {
    @Binding var searchQuery: String
    let matchCount: Int
    let currentMatchIndex: Int
    let placeholder: String
    @FocusState.Binding var isSearchFocused: Bool
    let onSelectPrevious: () -> Void
    let onSelectNext: () -> Void
    let onClose: () -> Void

    private var hasMatches: Bool {
        matchCount > 0
    }

    private var showNoMatches: Bool {
        !searchQuery.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty && matchCount == 0
    }

    var body: some View {
        HStack(spacing: Theme.smallPadding) {
            HStack(spacing: Theme.smallPadding) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(Theme.secondaryTextColor)

                TextField(placeholder, text: $searchQuery)
                    .textFieldStyle(.plain)
                    .font(Theme.uiFont)
                    .foregroundColor(Theme.primaryTextColor)
                    .focused($isSearchFocused)
                    .onSubmit { onSelectNext() }
                    .accessibilityIdentifier("findSearchField")

                if !searchQuery.isEmpty {
                    Button(action: { searchQuery = "" }) {
                        Image(systemName: "xmark.circle.fill")
                    }
                    .buttonStyle(.plain)
                    .foregroundColor(Theme.tertiaryTextColor)
                }
            }
            .padding(.horizontal, Theme.smallPadding + 2)
            .padding(.vertical, 6)
            .background(Theme.tertiaryBackgroundColor)
            .cornerRadius(Theme.smallRadius + 2)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius + 2)
                    .stroke(Theme.borderColor, lineWidth: 1)
            )

            if hasMatches {
                Text("\(currentMatchIndex + 1) of \(matchCount)")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .foregroundColor(Theme.secondaryTextColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Theme.tertiaryBackgroundColor)
                    .cornerRadius(6)
                    .accessibilityIdentifier("findMatchCount")
            } else if showNoMatches {
                Text("No matches")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(Theme.secondaryTextColor)
                    .padding(.horizontal, 6)
                    .padding(.vertical, 3)
                    .background(Theme.tertiaryBackgroundColor)
                    .cornerRadius(6)
            }

            HStack(spacing: 0) {
                Button(action: onSelectPrevious) {
                    Image(systemName: "chevron.up")
                        .frame(width: 24, height: 22)
                }
                .buttonStyle(.plain)
                .foregroundColor(Theme.secondaryTextColor)
                .disabled(!hasMatches)

                Rectangle()
                    .fill(Theme.borderColor)
                    .frame(width: 1, height: 18)

                Button(action: onSelectNext) {
                    Image(systemName: "chevron.down")
                        .frame(width: 24, height: 22)
                }
                .buttonStyle(.plain)
                .foregroundColor(Theme.secondaryTextColor)
                .disabled(!hasMatches)
            }
            .background(Theme.tertiaryBackgroundColor)
            .cornerRadius(Theme.smallRadius + 2)
            .overlay(
                RoundedRectangle(cornerRadius: Theme.smallRadius + 2)
                    .stroke(Theme.borderColor, lineWidth: 1)
            )

            Spacer()

            Button(action: onClose) {
                Image(systemName: "xmark")
                    .frame(width: 22, height: 22)
            }
            .buttonStyle(.plain)
            .foregroundColor(Theme.tertiaryTextColor)
        }
        .padding(.horizontal, Theme.mediumPadding)
        .padding(.vertical, Theme.smallPadding)
        .background(Theme.secondaryBackgroundColor.opacity(0.97))
        .cornerRadius(Theme.mediumRadius)
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
        .shadow(color: Color.black.opacity(0.2), radius: 8, x: 0, y: 4)
    }
}
