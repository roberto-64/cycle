import SwiftUI

/// The split bar under the monthly total, in the style of the app icon: flat solid pieces with slightly softened
/// corners and small gaps, one per category, as wide as its share of the spending, in the category's pastel colour,
/// with one soft neutral shadow. The segments glide open from the left, one after the other
/// (no overshoot: it must not stretch past the screen edge).
struct CategoryBar: View {
    struct Segment: Identifiable {
        let id: Int
        let color: Color
        let weight: Double
    }

    let segments: [Segment]
    var delay: Double = 0

    @State private var grown = false
    @Environment(\.colorScheme) private var scheme
    private let gap: CGFloat = 3

    var body: some View {
        GeometryReader { geo in
            let total = max(1, segments.reduce(0) { $0 + $1.weight })
            let usable = max(0, geo.size.width - gap * CGFloat(max(0, segments.count - 1)))
            HStack(spacing: gap) {
                ForEach(segments) { segment in
                    RoundedRectangle(cornerRadius: 6, style: .continuous)
                        .fill(segment.color)
                        .shadow(color: .black.opacity(scheme == .dark ? 0.6 : 0.22), radius: 4, x: 0, y: 3)
                        .frame(width: max(4, usable * CGFloat(segment.weight / total)))
                        .scaleEffect(x: grown ? 1 : 0.001, y: 1, anchor: .leading)
                        .animation(Motion.glide?.delay(delay + 0.08 * Double(segment.id)), value: grown)
                }
            }
        }
        .frame(height: 20)
        // Whatever happens, the bar never draws outside its own width (the mask is tall so the shadow still shows).
        .mask(Rectangle().padding(.vertical, -16))
        .onAppear { grown = true }
    }
}
