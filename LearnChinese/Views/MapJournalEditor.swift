import SwiftUI
import UIKit

nonisolated struct MapWordMatcher {
    struct Match: Equatable {
        let word: String
        let range: NSRange
    }

    private let candidates: [Character: [(form: String, word: String)]]

    init(words: [String]) {
        var forms: [(form: String, word: String)] = []
        for word in words {
            for form in HanziNormalizer.lookupKeys(for: word) { forms.append((form, word)) }
        }
        forms.sort { $0.form.count > $1.form.count }
        candidates = Dictionary(grouping: forms, by: { $0.form.first! })
    }

    /// Prefer 飞机场 to 飞机 at the same position. UIKit ranges use UTF-16,
    /// so keep the indices in the original string, including emoji and newlines.
    func matches(in text: String) -> [Match] {
        var matches = [Match]()
        var index = text.startIndex
        while index < text.endIndex {
            if let hit = candidates[text[index]]?.first(where: { text[index...].hasPrefix($0.form) }) {
                let end = text.index(index, offsetBy: hit.form.count)
                matches.append(Match(word: hit.word, range: NSRange(index..<end, in: text)))
                index = end
            } else {
                text.formIndex(after: &index)
            }
        }
        return matches
    }
}

struct MapJournalEditor: UIViewRepresentable {
    @Binding var text: String
    @Binding var used: Set<String>
    let map: WordMap
    let editable: Bool

    func makeUIView(context: Context) -> JournalTextView {
        let view = JournalTextView()
        view.isEditable = editable
        let style = NSMutableParagraphStyle()
        style.lineSpacing = 10
        let attributes: [NSAttributedString.Key: Any] = [
            .font: UIFont.preferredFont(forTextStyle: .title3),
            .foregroundColor: UIColor(MapInk.text),
            .paragraphStyle: style
        ]
        view.attributedText = NSAttributedString(string: text, attributes: attributes)
        view.typingAttributes = attributes
        view.adjustsFontForContentSizeCategory = true
        view.backgroundColor = .clear
        view.tintColor = UIColor(MapInk.accent)
        view.textContainerInset = UIEdgeInsets(top: 14, left: 15, bottom: 20, right: 15)
        view.keyboardDismissMode = .interactive
        view.delegate = context.coordinator
        view.show(context.coordinator.matcher.matches(in: text), animated: false)
        return view
    }

    func updateUIView(_ view: JournalTextView, context: Context) {
        // UIKit owns selection and marked text for the lifetime of this sheet.
        context.coordinator.parent = self
    }

    func makeCoordinator() -> Coordinator { Coordinator(self) }

    final class Coordinator: NSObject, UITextViewDelegate {
        var parent: MapJournalEditor
        let matcher: MapWordMatcher
        private var awaitingCommit = false

        init(_ parent: MapJournalEditor) {
            self.parent = parent
            matcher = MapWordMatcher(words: parent.map.nodes.map(\.id))
        }

        func textViewDidChange(_ textView: UITextView) {
            guard let view = textView as? JournalTextView else { return }
            parent.text = view.text
            awaitingCommit = view.markedTextRange != nil
            guard !awaitingCommit else { return }
            let matches = matcher.matches(in: view.text)
            parent.used = Set(matches.map(\.word))
            view.show(matches, animated: !UIAccessibility.isReduceMotionEnabled)
        }

        func textViewDidChangeSelection(_ textView: UITextView) {
            // A Chinese keyboard can finish composition by removing the
            // marked range without sending another text change.
            if awaitingCommit && textView.markedTextRange == nil {
                textViewDidChange(textView)
            }
        }
    }
}

/// Keep the pen marks out of the text storage so they cannot affect composition,
/// the caret or undo. One layer per line fragment lets a new word draw itself.
final class JournalTextView: UITextView, NSTextLayoutManagerDelegate {
    private var marks = [CAShapeLayer]()
    private var matches = [MapWordMatcher.Match]()
    private var protectedBreaks = IndexSet()
    private var lastSize = CGSize.zero
    private var needsHighlights = true
    private var newRanges = Set<NSRange>()
    private var focusedOnce = false

    override func didMoveToWindow() {
        super.didMoveToWindow()
        if window != nil, isEditable, !focusedOnce {
            focusedOnce = true
            becomeFirstResponder()
        }
    }

    func show(_ updated: [MapWordMatcher.Match], animated: Bool) {
        newRanges.formIntersection(updated.map(\.range))
        if animated {
            var remaining = Dictionary(grouping: matches, by: \.word).mapValues(\.count)
            // Match existing occurrences furthest from the caret first.
            let caret = selectedRange.location
            for hit in updated.sorted(by: { abs(NSMaxRange($0.range) - caret) > abs(NSMaxRange($1.range) - caret) }) {
                if remaining[hit.word, default: 0] > 0 { remaining[hit.word, default: 0] -= 1 }
                else { newRanges.insert(hit.range) }
            }
        }
        matches = updated
        // Only forbid soft breaks inside a match. A break between adjacent
        // matches remains legal, and no invisible characters enter the journal.
        var breaks = IndexSet()
        for match in updated where match.range.length > 1 {
            breaks.insert(integersIn: (match.range.location + 1)..<NSMaxRange(match.range))
        }
        if breaks != protectedBreaks {
            protectedBreaks = breaks
            if let manager = textLayoutManager, let content = manager.textContentManager {
                manager.delegate = self
                manager.invalidateLayout(for: content.documentRange)
            }
        }
        needsHighlights = true
        setNeedsLayout()
    }

    func textLayoutManager(_ manager: NSTextLayoutManager, shouldBreakLineBefore location: NSTextLocation,
                           hyphenating: Bool) -> Bool {
        guard let content = manager.textContentManager else { return true }
        let offset = content.offset(from: content.documentRange.location, to: location)
        return !protectedBreaks.contains(offset)
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        guard markedTextRange == nil, needsHighlights || lastSize != contentSize else { return }
        needsHighlights = false
        lastSize = contentSize
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        var index = 0
        for match in matches {
            guard let start = position(from: beginningOfDocument, offset: match.range.location),
                  let end = position(from: start, offset: match.range.length),
                  let range = textRange(from: start, to: end) else { continue }
            // UIKit can split one visual line into several selection rects
            // after an edit. Draw one continuous stroke per line.
            var lines = [CGRect]()
            for selection in selectionRects(for: range) where selection.rect.width > 0 {
                let rect = selection.rect
                if let last = lines.last, last.minY <= rect.midY, rect.midY < last.maxY {
                    lines[lines.count - 1] = last.union(rect)
                } else {
                    lines.append(rect)
                }
            }
            for rect in lines {
                if index == marks.count {
                    let mark = CAShapeLayer()
                    mark.fillColor = nil
                    mark.lineWidth = 1.9
                    mark.lineCap = .round
                    layer.addSublayer(mark)
                    marks.append(mark)
                }
                let mark = marks[index]
                let y = rect.minY + min(rect.height, font?.lineHeight ?? rect.height)
                let path = UIBezierPath()
                path.move(to: CGPoint(x: rect.minX + 2, y: y + 1))
                path.addQuadCurve(to: CGPoint(x: rect.maxX - 2, y: y),
                                  controlPoint: CGPoint(x: rect.midX, y: y - 1))
                mark.path = path.cgPath
                mark.strokeColor = UIColor(MapInk.accent).resolvedColor(with: traitCollection)
                    .withAlphaComponent(0.78).cgColor
                if newRanges.contains(match.range) {
                    let draw = CABasicAnimation(keyPath: "strokeEnd")
                    draw.fromValue = 0
                    draw.toValue = 1
                    draw.duration = 0.22
                    draw.timingFunction = CAMediaTimingFunction(name: .easeOut)
                    mark.add(draw, forKey: "underline")
                }
                index += 1
            }
        }
        while marks.count > index { marks.removeLast().removeFromSuperlayer() }
        newRanges.removeAll()
        CATransaction.commit()
    }
}
