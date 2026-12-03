import SwiftUI

/// A still stand-in for one row while its content loads. It keeps the layout from jumping when
/// the content arrives. It has nothing to read, so VoiceOver skips it.
struct PlaceholderRow: View {
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Capsule()
                .frame(width: 170, height: 12)
            Capsule()
                .frame(width: 110, height: 10)
        }
        .foregroundStyle(palette.border.color)
        .frame(maxWidth: .infinity, minHeight: ControlMetrics.minimumHeight, alignment: .leading)
        .padding(12)
        .background(palette.muted.color, in: RoundedRectangle(cornerRadius: Radius.lg))
        .accessibilityHidden(true)
    }
}

/// A short stack of placeholder rows with one spoken label, such as "Loading hymns".
struct PlaceholderList: View {
    var count = 3
    let label: String

    var body: some View {
        VStack(spacing: 8) {
            ForEach(0..<count, id: \.self) { _ in
                PlaceholderRow()
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
    }
}
