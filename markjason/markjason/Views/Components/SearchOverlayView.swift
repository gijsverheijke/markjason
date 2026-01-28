import SwiftUI
import AppKit

/// CMD+K search overlay (command palette)
struct SearchOverlayView: View {
    @Bindable var viewModel: SearchOverlayViewModel
    @FocusState private var isSearchFieldFocused: Bool
    
    var body: some View {
        GeometryReader { geometry in
            ZStack {
                // Backdrop
                Color.black.opacity(0.4)
                    .ignoresSafeArea()
                    .onTapGesture {
                        viewModel.hide()
                    }
                
                // Search panel - centered horizontally, 20% from top
                VStack(spacing: 0) {
                    searchPanel
                }
                .frame(width: 500)
                .frame(maxHeight: 400)
                .position(
                    x: geometry.size.width / 2,
                    y: geometry.size.height * 0.2 + 200 // 20% from top + half of max height
                )
            }
        }
        .onAppear {
            isSearchFieldFocused = true
        }
        .searchOverlayKeyHandler(
            onEscape: { viewModel.hide() },
            onArrowUp: { viewModel.selectPrevious() },
            onArrowDown: { viewModel.selectNext() },
            onEnter: { viewModel.openSelected() }
        )
    }
    
    private var searchPanel: some View {
        VStack(spacing: 0) {
            // Search field
            searchField
            
            // Results
            if !viewModel.results.isEmpty {
                Divider()
                    .background(Theme.borderColor)
                
                resultsSection
            } else if !viewModel.searchText.isEmpty {
                Divider()
                    .background(Theme.borderColor)
                
                emptyState
            }
            
            // Footer with hints
            Divider()
                .background(Theme.borderColor)
            
            footer
        }
        .background(Theme.secondaryBackgroundColor)
        .clipShape(RoundedRectangle(cornerRadius: Theme.mediumRadius))
        .overlay(
            RoundedRectangle(cornerRadius: Theme.mediumRadius)
                .stroke(Theme.borderColor, lineWidth: 1)
        )
        .shadow(color: .black.opacity(0.3), radius: 20, x: 0, y: 10)
    }
    
    private var searchField: some View {
        HStack(spacing: 10) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 14, weight: .medium))
                .foregroundColor(Theme.tertiaryTextColor)
            
            TextField("Search recents...", text: $viewModel.searchText)
                .textFieldStyle(.plain)
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.primaryTextColor)
                .focused($isSearchFieldFocused)
                .onSubmit {
                    viewModel.openSelected()
                }
            
            if !viewModel.searchText.isEmpty {
                Button {
                    viewModel.searchText = ""
                } label: {
                    Image(systemName: "xmark.circle.fill")
                        .font(.system(size: 14))
                        .foregroundColor(Theme.tertiaryTextColor)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 12)
    }
    
    private var resultsSection: some View {
        ScrollViewReader { scrollProxy in
            ScrollView {
                LazyVStack(spacing: 0, pinnedViews: [.sectionHeaders]) {
                    ForEach(groupedResults, id: \.category) { group in
                        Section {
                            ForEach(Array(group.results.enumerated()), id: \.element.id) { localIndex, result in
                                let globalIndex = globalIndex(for: result)
                                SearchResultRow(
                                    result: result,
                                    isSelected: globalIndex == viewModel.selectedIndex,
                                    onSelect: {
                                        viewModel.openResult(result)
                                    }
                                )
                                .id(result.id)
                            }
                        } header: {
                            sectionHeader(group.category.rawValue)
                        }
                    }
                }
                .padding(.vertical, 4)
            }
            .frame(maxHeight: 280)
            .onChange(of: viewModel.selectedIndex) { _, newIndex in
                if newIndex < viewModel.results.count {
                    withAnimation(.easeOut(duration: 0.1)) {
                        scrollProxy.scrollTo(viewModel.results[newIndex].id, anchor: .center)
                    }
                }
            }
        }
    }
    
    private var emptyState: some View {
        VStack(spacing: 8) {
            Image(systemName: "magnifyingglass")
                .font(.system(size: 24))
                .foregroundColor(Theme.tertiaryTextColor)
            
            Text("No results found")
                .font(Theme.sidebarFont)
                .foregroundColor(Theme.secondaryTextColor)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 32)
    }
    
    private var footer: some View {
        HStack(spacing: 16) {
            footerHint(key: "↵", label: "Open")
            footerHint(key: "↑↓", label: "Navigate")
            footerHint(key: "esc", label: "Close")
        }
        .frame(maxWidth: .infinity)
        .padding(.horizontal, 14)
        .padding(.vertical, 8)
    }
    
    private func footerHint(key: String, label: String) -> some View {
        HStack(spacing: 4) {
            Text(key)
                .font(.system(size: 10, weight: .medium, design: .monospaced))
                .foregroundColor(Theme.secondaryTextColor)
                .padding(.horizontal, 5)
                .padding(.vertical, 2)
                .background(
                    RoundedRectangle(cornerRadius: 3)
                        .fill(Theme.tertiaryBackgroundColor)
                )
            
            Text(label)
                .font(.system(size: 11))
                .foregroundColor(Theme.tertiaryTextColor)
        }
    }
    
    private func sectionHeader(_ title: String) -> some View {
        HStack {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundColor(Theme.tertiaryTextColor)
                .textCase(.uppercase)
            
            Spacer()
        }
        .padding(.horizontal, 12)
        .padding(.vertical, 6)
        .background(Theme.secondaryBackgroundColor)
    }
    
    // MARK: - Helpers
    
    /// Group results by category for section display
    private var groupedResults: [(category: SearchResultCategory, results: [SearchResult])] {
        var groups: [(category: SearchResultCategory, results: [SearchResult])] = []
        
        for category in SearchResultCategory.allCases {
            let categoryResults = viewModel.results.filter { $0.category == category }
            if !categoryResults.isEmpty {
                groups.append((category: category, results: categoryResults))
            }
        }
        
        return groups
    }
    
    /// Get the global index of a result in the flat results array
    private func globalIndex(for result: SearchResult) -> Int {
        viewModel.results.firstIndex(where: { $0.id == result.id }) ?? 0
    }
}

// MARK: - Key Handler

/// Modifier to handle keyboard events for the search overlay using local event monitor
struct SearchOverlayKeyHandler: ViewModifier {
    let onEscape: () -> Void
    let onArrowUp: () -> Void
    let onArrowDown: () -> Void
    let onEnter: () -> Void
    
    @State private var eventMonitor: Any?
    
    func body(content: Content) -> some View {
        content
            .onAppear {
                eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                    switch event.keyCode {
                    case 53: // Escape
                        onEscape()
                        return nil // Consume the event
                    case 126: // Arrow Up
                        onArrowUp()
                        return nil
                    case 125: // Arrow Down
                        onArrowDown()
                        return nil
                    case 36: // Return/Enter
                        onEnter()
                        return nil
                    default:
                        return event // Pass through other keys
                    }
                }
            }
            .onDisappear {
                if let monitor = eventMonitor {
                    NSEvent.removeMonitor(monitor)
                    eventMonitor = nil
                }
            }
    }
}

extension View {
    func searchOverlayKeyHandler(
        onEscape: @escaping () -> Void,
        onArrowUp: @escaping () -> Void,
        onArrowDown: @escaping () -> Void,
        onEnter: @escaping () -> Void
    ) -> some View {
        modifier(SearchOverlayKeyHandler(
            onEscape: onEscape,
            onArrowUp: onArrowUp,
            onArrowDown: onArrowDown,
            onEnter: onEnter
        ))
    }
}

#Preview {
    ZStack {
        Theme.backgroundColor.ignoresSafeArea()
        
        SearchOverlayView(viewModel: {
            let vm = SearchOverlayViewModel()
            vm.isVisible = true
            return vm
        }())
    }
    .frame(width: 800, height: 600)
}
