import AppKit
import SwiftUI

/// Captures native macOS scroll-wheel and trackpad two-finger scroll events
/// so users can smoothly rotate the micrometer thimble directly under the pointer.
struct ScrollWheelOverlay: NSViewRepresentable {
    let onScroll: (_ deltaY: CGFloat, _ deltaX: CGFloat, _ isShiftHeld: Bool, _ isOptionHeld: Bool) -> Void

    func makeNSView(context: Context) -> ScrollWheelNSView {
        let view = ScrollWheelNSView()
        view.onScroll = onScroll
        return view
    }

    func updateNSView(_ nsView: ScrollWheelNSView, context: Context) {
        nsView.onScroll = onScroll
    }
}

final class ScrollWheelNSView: NSView {
    var onScroll: ((_ deltaY: CGFloat, _ deltaX: CGFloat, _ isShiftHeld: Bool, _ isOptionHeld: Bool) -> Void)?

    override var acceptsFirstResponder: Bool { false }

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Let clicks and drags pass through to SwiftUI gestures while still receiving scrollWheel
        return nil
    }

    nonisolated(unsafe) private var eventMonitor: Any?

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        removeMonitor()
        guard window != nil else { return }
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .scrollWheel) { [weak self] event in
            guard let self, let window = self.window, event.window === window else {
                return event
            }
            let localPoint = self.convert(event.locationInWindow, from: nil)
            guard self.bounds.contains(localPoint) else {
                return event
            }
            let flags = event.modifierFlags
            let shift = flags.contains(.shift)
            let option = flags.contains(.option)
            let dy = event.hasPreciseScrollingDeltas ? event.scrollingDeltaY : event.scrollingDeltaY * 6.0
            let dx = event.hasPreciseScrollingDeltas ? event.scrollingDeltaX : event.scrollingDeltaX * 6.0
            self.onScroll?(dy, dx, shift, option)
            return nil
        }
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil {
            removeMonitor()
        }
        super.viewWillMove(toWindow: newWindow)
    }

    deinit {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
        }
    }

    private func removeMonitor() {
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
}
