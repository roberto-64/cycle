import SwiftUI

/// The split bar under the monthly total: one rounded segment per category, as wide as its share
/// of the spending, in the category's colour (the same colours as the app icon). The segments
/// spring open from the left, one after the other.
struct CategoryBar: View {
    struct Segment: Identifiable {
        let id: Int
        let color: Color
        let weight: Double
    }

    let segments: [Segment]
    var delay: Double = 0

    @State private var grown = false
    private let gap: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let total = max(1, segments.reduce(0) { $0 + $1.weight })
            let usable = max(0, geo.size.width - gap * CGFloat(max(0, segments.count - 1)))
            HStack(spacing: gap) {
                ForEach(segments) { segment in
                    RoundedRectangle(cornerRadius: 8, style: .continuous)
                        .fill(segment.color)
                        .frame(width: max(4, usable * CGFloat(segment.weight / total)))
                        .scaleEffect(x: grown ? 1 : 0.001, y: 1, anchor: .leading)
                        .animation(Motion.bounce?.delay(delay + 0.08 * Double(segment.id)), value: grown)
                }
            }
        }
        .frame(height: 16)
        .onAppear { grown = true }
    }
}
