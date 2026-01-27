import SwiftUI
import AppKit

/// Wraps SwiftUI content in an NSHostingView that overrides cursor rects.
/// Use this for floating UI that appears over NSTextView to ensure arrow cursor.
struct ArrowCursorWrapper<Content: View>: NSViewRepresentable {
    let content: Content
    
    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
    
    func makeNSView(context: Context) -> ArrowCursorHostingView<Content> {
        let view = ArrowCursorHostingView(rootView: content)
        view.wantsLayer = true
        view.layer?.backgroundColor = .clear
        return view
    }
    
    func updateNSView(_ nsView: ArrowCursorHostingView<Content>, context: Context) {
        nsView.rootView = content
    }
}

final class ArrowCursorHostingView<Content: View>: NSHostingView<Content> {
    
    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        
        // Remove existing tracking areas
        trackingAreas.forEach { removeTrackingArea($0) }
        
        // Add tracking area for cursor updates
        let area = NSTrackingArea(
            rect: bounds,
            options: [.cursorUpdate, .activeInKeyWindow, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
    }
    
    override func resetCursorRects() {
        discardCursorRects()
        addCursorRect(bounds, cursor: .arrow)
    }
    
    override func cursorUpdate(with event: NSEvent) {
        NSCursor.arrow.set()
    }
}
