import SwiftUI

/// A short tag. Read-only, or removable with a button that has a 44 pt touch target.
public struct BiteChip: View {
    private let title: Text
    private let removal: (label: Text, action: () -> Void)?

    /// A read-only chip.
    public init(_ title: Text) {
        self.title = title
        self.removal = nil
    }

    /// A chip with a remove button.
    /// - Parameters:
    ///   - title: The tag.
    ///   - removeLabel: What VoiceOver reads for the remove button, such as "Remove Breakfast".
    ///   - onRemove: Called when the user removes the chip.
    public init(_ title: Text, removeLabel: Text, onRemove: @escaping () -> Void) {
        self.title = title
        self.removal = (removeLabel, onRemove)
    }

    /// The chip's view hierarchy.
    public var body: some View {
        HStack(spacing: BiteSpacing.xxSmall) {
            title
                .font(.biteCallout)
                .foregroundStyle(.biteTextPrimary)
            if let removal {
                Button(action: removal.action) {
                    Image(systemName: "xmark.circle.fill")
                        .font(.biteCallout)
                        .foregroundStyle(.biteTextSecondary)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityLabel(removal.label)
                .padding(.vertical, -BiteSpacing.small)
                .padding(.trailing, -BiteSpacing.small)
            }
        }
        .padding(.horizontal, BiteSpacing.small)
        .padding(.vertical, BiteSpacing.xSmall)
        .background(.biteSurfaceMuted, in: Capsule())
    }
}

/// Lays out views left to right, wrapping onto new lines like words in a paragraph.
public struct ChipFlowLayout: Layout {
    private let spacing: CGFloat

    /// Creates a layout with `spacing` between chips and between lines.
    public init(spacing: CGFloat = BiteSpacing.xSmall) {
        self.spacing = spacing
    }

    /// The size needed for `subviews` within the proposed width.
    public func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = rows(for: subviews, width: proposal.width ?? .infinity)
        let width = rows.map(\.width).max() ?? 0
        let height = rows.map(\.height).reduce(0, +) + spacing * CGFloat(max(rows.count - 1, 0))
        return CGSize(width: width, height: height)
    }

    /// Places `subviews` in rows within `bounds`.
    public func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        var y = bounds.minY
        for row in rows(for: subviews, width: bounds.width) {
            var x = bounds.minX
            for index in row.indices {
                let size = size(of: subviews[index], maxWidth: bounds.width)
                subviews[index].place(
                    at: CGPoint(x: x, y: y + (row.height - size.height) / 2),
                    proposal: ProposedViewSize(size)
                )
                x += size.width + spacing
            }
            y += row.height + spacing
        }
    }

    private struct Row {
        var indices: [Int] = []
        var width: CGFloat = 0
        var height: CGFloat = 0
    }

    private func rows(for subviews: Subviews, width: CGFloat) -> [Row] {
        var rows: [Row] = []
        var current = Row()
        for index in subviews.indices {
            let size = size(of: subviews[index], maxWidth: width)
            let needed = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            if needed > width, !current.indices.isEmpty {
                rows.append(current)
                current = Row()
            }
            current.width = current.indices.isEmpty ? size.width : current.width + spacing + size.width
            current.height = max(current.height, size.height)
            current.indices.append(index)
        }
        if !current.indices.isEmpty {
            rows.append(current)
        }
        return rows
    }

    /// A chip's single-line size, or, when that's wider than a row, its size wrapped to the
    /// row's width, so large text wraps instead of being cut off.
    private func size(of subview: LayoutSubview, maxWidth: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        guard ideal.width > maxWidth else { return ideal }
        return subview.sizeThatFits(ProposedViewSize(width: maxWidth, height: nil))
    }
}

#Preview("Light", traits: .sizeThatFitsLayout) {
    ChipPreview()
}

#Preview("Dark", traits: .sizeThatFitsLayout) {
    ChipPreview()
        .preferredColorScheme(.dark)
}

#Preview("AX5", traits: .sizeThatFitsLayout) {
    ChipPreview()
        .dynamicTypeSize(.accessibility5)
}

private struct ChipPreview: View {
    @State private var tags = ["Breakfast", "Home-cooked", "High protein", "Spicy"]

    var body: some View {
        VStack(alignment: .leading, spacing: BiteSpacing.medium) {
            ChipFlowLayout {
                ForEach(tags, id: \.self) { tag in
                    BiteChip(Text(verbatim: tag), removeLabel: Text(verbatim: "Remove \(tag)")) {
                        tags.removeAll { $0 == tag }
                    }
                }
            }
            ChipFlowLayout {
                ForEach(tags, id: \.self) { BiteChip(Text(verbatim: $0)) }
            }
        }
        .frame(width: 320, alignment: .leading)
        .padding(BiteSpacing.large)
        .background(.biteSurface)
    }
}
