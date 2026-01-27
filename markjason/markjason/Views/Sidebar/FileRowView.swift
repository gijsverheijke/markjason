import AppKit
import SwiftUI

/// Custom row view for file browser items
class FileRowView: NSView {
    private let iconImageView: NSImageView
    private let nameLabel: NSTextField
    private let node: FileTreeNode
    private var isExpanded: Bool

    init(node: FileTreeNode, isExpanded: Bool) {
        self.node = node
        self.isExpanded = isExpanded

        iconImageView = NSImageView()
        nameLabel = NSTextField(labelWithString: node.name)

        super.init(frame: .zero)

        setupViews()
        configure()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    private func setupViews() {
        iconImageView.translatesAutoresizingMaskIntoConstraints = false
        iconImageView.imageScaling = .scaleProportionallyUpOrDown

        nameLabel.translatesAutoresizingMaskIntoConstraints = false
        nameLabel.font = NSFont(name: "iAWriterQuattroS-Regular", size: 13) ?? NSFont.systemFont(ofSize: 13)
        nameLabel.textColor = Theme.secondaryTextColor.nsColor
        nameLabel.lineBreakMode = .byTruncatingTail
        nameLabel.cell?.truncatesLastVisibleLine = true

        addSubview(iconImageView)
        addSubview(nameLabel)

        NSLayoutConstraint.activate([
            iconImageView.leadingAnchor.constraint(equalTo: leadingAnchor, constant: 4),
            iconImageView.centerYAnchor.constraint(equalTo: centerYAnchor),
            iconImageView.widthAnchor.constraint(equalToConstant: 16),
            iconImageView.heightAnchor.constraint(equalToConstant: 16),

            nameLabel.leadingAnchor.constraint(equalTo: iconImageView.trailingAnchor, constant: 6),
            nameLabel.trailingAnchor.constraint(equalTo: trailingAnchor, constant: -4),
            nameLabel.centerYAnchor.constraint(equalTo: centerYAnchor)
        ])
    }

    private func configure() {
        if node.isDirectory {
            let iconName = isExpanded ? "folder.fill" : "folder"
            iconImageView.image = NSImage(systemSymbolName: iconName, accessibilityDescription: "Folder")
            iconImageView.contentTintColor = Theme.tertiaryTextColor.nsColor
        } else if let fileType = node.fileType {
            iconImageView.image = NSImage(systemSymbolName: iconName(for: fileType), accessibilityDescription: fileType.displayName)
            iconImageView.contentTintColor = iconColor(for: fileType)
        } else {
            iconImageView.image = NSImage(systemSymbolName: "doc", accessibilityDescription: "File")
            iconImageView.contentTintColor = Theme.tertiaryTextColor.nsColor
        }
    }

    private func iconName(for type: DocumentType) -> String {
        switch type {
        case .markdown: return "doc.text"
        case .json: return "curlybraces"
        case .env: return "key.fill"
        }
    }

    private func iconColor(for type: DocumentType) -> NSColor {
        switch type {
        case .markdown: return Theme.markdownColor.opacity(0.7).nsColor
        case .json: return Theme.jsonColor.opacity(0.7).nsColor
        case .env: return Theme.envColor.opacity(0.7).nsColor
        }
    }

    func updateExpansionState(_ expanded: Bool) {
        guard isExpanded != expanded else { return }
        isExpanded = expanded
        configure()
    }
}
