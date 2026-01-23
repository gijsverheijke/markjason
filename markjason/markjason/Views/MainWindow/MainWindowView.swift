import SwiftUI

/// Alternative window layout (currently unused - ContentView is the main entry point)
struct MainWindowView: View {
    @Binding var document: MarkjasonDocument
    @State private var fileBrowserViewModel = FileBrowserViewModel()
    @State private var selectedFileURL: URL?
    @State private var columnVisibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $columnVisibility) {
            FileBrowserView(viewModel: fileBrowserViewModel, selectedFileURL: $selectedFileURL)
                .navigationSplitViewColumnWidth(
                    min: Constants.sidebarMinWidth,
                    ideal: Constants.sidebarIdealWidth,
                    max: Constants.sidebarMaxWidth
                )
        } detail: {
            Text("Editor placeholder")
        }
        .background(Theme.backgroundColor)
    }
}
