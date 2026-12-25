// Plain text in a box, for reading or editing. macOS text substitutions are off, so quotes and dashes stay as typed.
import SwiftUI
import AppKit

final class PlainTextView: NSTextView {
    // Files dropped here go to the window, which decides what to do with them.
    override func updateDragTypeRegistration() { unregisterDraggedTypes() }
    override func paste(_ sender: Any?) { pasteAsPlainText(sender) }
}
struct CodeView: NSViewRepresentable {
    @Environment(\.pal) private var p
    @Binding var text: String
    let label: String, editable: Bool
    init(_ label: String, _ text: Binding<String>, editable: Bool = true) { self.label = label; _text = text; self.editable = editable }
    init(_ label: String, reading text: String) { self.label = label; _text = .constant(text); editable = false }

    @MainActor final class Keeper: NSObject, NSTextViewDelegate {
        var text: Binding<String>
        init(_ t: Binding<String>) { text = t }
        func textDidChange(_ n: Notification) { if let v = n.object as? NSTextView { text.wrappedValue = v.string } }
    }
    func makeCoordinator() -> Keeper { Keeper($text) }
    func makeNSView(context: Context) -> NSScrollView {
        let store = NSTextStorage(), lay = NSLayoutManager(), box = NSTextContainer(size: CGSize(width: 0, height: CGFloat.greatestFiniteMagnitude))
        store.addLayoutManager(lay); lay.addTextContainer(box); box.widthTracksTextView = true
        let v = PlainTextView(frame: .zero, textContainer: box)
        v.isRichText = false; v.allowsUndo = true; v.usesFindBar = true
        v.isAutomaticQuoteSubstitutionEnabled = false; v.isAutomaticDashSubstitutionEnabled = false; v.isAutomaticTextReplacementEnabled = false; v.isAutomaticSpellingCorrectionEnabled = false
        v.isAutomaticLinkDetectionEnabled = false; v.isAutomaticDataDetectionEnabled = false; v.isContinuousSpellCheckingEnabled = false; v.isGrammarCheckingEnabled = false; v.smartInsertDeleteEnabled = false
        v.drawsBackground = false; v.textContainerInset = CGSize(width: 6, height: 9); v.isVerticallyResizable = true; v.autoresizingMask = [.width]; v.maxSize = CGSize(width: CGFloat.greatestFiniteMagnitude, height: .greatestFiniteMagnitude)
        v.delegate = context.coordinator
        let s = NSScrollView(); s.documentView = v; s.hasVerticalScroller = true; s.autohidesScrollers = true; s.scrollerStyle = .overlay; s.drawsBackground = false; s.borderType = .noBorder
        return s
    }
    func updateNSView(_ s: NSScrollView, context: Context) {
        guard let v = s.documentView as? NSTextView else { return }
        context.coordinator.text = $text
        let font = p.mac ? NSFont.systemFont(ofSize: 13) : .monospacedSystemFont(ofSize: 12.5, weight: .regular), ink = NSColor(p.tx)
        let para = NSMutableParagraphStyle(); para.lineSpacing = 3
        v.isEditable = editable; v.isSelectable = true; v.insertionPointColor = NSColor(p.ac); v.setAccessibilityLabel(label)
        v.selectedTextAttributes = [.backgroundColor: NSColor(p.ac).withAlphaComponent(0.35), .foregroundColor: ink]
        v.typingAttributes = [.font: font, .foregroundColor: ink, .paragraphStyle: para]
        if v.string != text { v.string = text; v.undoManager?.removeAllActions(withTarget: v.textStorage as Any); v.scroll(.zero) }
        if let st = v.textStorage { st.setAttributes(v.typingAttributes, range: NSRange(location: 0, length: st.length)) }
    }
}
extension View {
    /// The sunken box around text.
    func boxed(_ p: Palette) -> some View { background(RoundedRectangle(cornerRadius: p.mac ? 6 : 5).fill(p.mac ? p.sf.opacity(0.7) : p.dim)).overlay(RoundedRectangle(cornerRadius: p.mac ? 6 : 5).strokeBorder(p.bd, lineWidth: p.hairline)).clipShape(RoundedRectangle(cornerRadius: p.mac ? 6 : 5)) }
}
