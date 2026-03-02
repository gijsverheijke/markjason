import SwiftUI

struct SmartPasteBanner: View {
    let action: String
    let changes: [String]?
    @Binding var isVisible: Bool
    
    var body: some View {
        HStack(spacing: Theme.mediumPadding) {
            Image(systemName: iconName)
                .font(.system(size: 14))
                .foregroundColor(Theme.successColor)
            
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 13, weight: .medium))
                    .foregroundColor(Theme.primaryTextColor)
                
                if let changeList = changes, !changeList.isEmpty {
                    Text(changeList.joined(separator: ", "))
                        .font(.system(size: 11))
                        .foregroundColor(Theme.secondaryTextColor)
                }
            }
            
            Spacer()
            
            Button {
                isVisible = false
            } label: {
                Image(systemName: "xmark.circle.fill")
                    .font(.system(size: 16))
                    .foregroundColor(Theme.tertiaryTextColor)
            }
            .buttonStyle(.plain)
        }
        .padding(.horizontal, Theme.largePadding)
        .padding(.vertical, Theme.mediumPadding)
        .background(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .fill(Theme.successColor.opacity(0.15))
        )
        .overlay(
            RoundedRectangle(cornerRadius: Theme.smallRadius)
                .stroke(Theme.successColor.opacity(0.3), lineWidth: 1)
        )
        .padding(.horizontal, Theme.largePadding)
        .padding(.top, Theme.mediumPadding)
    }
    
    private var iconName: String {
        switch action {
        case "formatted":
            return "paintbrush.fill"
        case "repaired":
            return "wrench.and.screwdriver.fill"
        default:
            return "checkmark.circle.fill"
        }
    }
    
    private var title: String {
        switch action {
        case "formatted":
            return "JSON formatted"
        case "repaired":
            return "JSON repaired and formatted"
        default:
            return "Paste complete"
        }
    }
}

#Preview {
    VStack(spacing: 20) {
        SmartPasteBanner(
            action: "formatted",
            changes: nil,
            isVisible: .constant(true)
        )
        
        SmartPasteBanner(
            action: "repaired",
            changes: ["Removed trailing commas", "Converted single quotes to double quotes"],
            isVisible: .constant(true)
        )
    }
    .frame(width: 500)
    .padding()
    .background(Theme.backgroundColor)
}
