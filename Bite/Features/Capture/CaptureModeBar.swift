import BiteDesignSystem
import SwiftUI

/// The bottom bar of capture modes, like the Camera app's.
struct CaptureModeBar: View {
    let selection: CaptureMode
    let onSelect: (CaptureMode) -> Void

    var body: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal) {
                HStack(spacing: BiteSpacing.xxSmall) {
                    ForEach(CaptureMode.allCases) { mode in
                        ModeButton(mode: mode, isSelected: mode == selection) { onSelect(mode) }
                            .id(mode)
                    }
                }
                .padding(BiteSpacing.xxSmall)
            }
            .onAppear { proxy.scrollTo(selection, anchor: .center) }
            .onChange(of: selection) { _, mode in
                withAnimation(.snappy(duration: 0.2)) { proxy.scrollTo(mode, anchor: .center) }
            }
        }
        // Like a tab bar: capped, with the Large Content Viewer for bigger sizes.
        .dynamicTypeSize(...DynamicTypeSize.accessibility1)
        .scrollIndicators(.hidden)
        .scrollBounceBehavior(.basedOnSize, axes: .horizontal)
        .glassEffect(.regular, in: .capsule)
        .fixedSize(horizontal: false, vertical: true)
        .padding(.horizontal, BiteSpacing.medium)
        .padding(.bottom, BiteSpacing.xSmall)
    }
}

private struct ModeButton: View {
    let mode: CaptureMode
    let isSelected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(mode.title)
                .font(.biteCallout.weight(isSelected ? .semibold : .regular))
                .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, BiteSpacing.small)
                .frame(minHeight: 44)
                .background {
                    if isSelected {
                        Capsule().fill(.biteProminentFill)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityShowsLargeContentViewer()
        .accessibilityAddTraits(isSelected ? .isSelected : [])
        .accessibilityIdentifier("capture-mode-\(mode.rawValue)")
    }
}
