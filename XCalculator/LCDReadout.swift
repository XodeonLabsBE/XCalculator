import SwiftUI

/// The readout takes ungrouped, ASCII numbers. Locale-specific formatting belongs
/// to the expression, accessibility label and history, never the segment decoder.
struct LCDReadout: View {
    let value: String
    let hasMemory: Bool
    let hasError: Bool

    private let ink = Color(red: 0.025, green: 0.055, blue: 0.055)

    var body: some View {
        let bezel = RoundedRectangle(cornerRadius: 13, style: .continuous)
        let panel = RoundedRectangle(cornerRadius: 8, style: .continuous)
        HStack(spacing: 4) {
            VStack(spacing: 1) {
                Text("M").opacity(hasMemory ? 1 : 0)
                Text("−").opacity(value.hasPrefix("-") ? 1 : 0)
                Text("E").opacity(hasError ? 1 : 0)
            }
            .font(.system(size: 14, weight: .black, design: .rounded))
            .foregroundStyle(ink)
            .frame(width: 17)

            let magnitude = value.hasPrefix("-") ? String(value.dropFirst()) : value
            Canvas { context, size in
                Self.draw(magnitude, in: &context, size: size, color: ink)
            }
        }
        .padding(.horizontal, 9)
        .padding(.vertical, 6)
        .background {
            panel.fill(LinearGradient(
                colors: [Color(red: 0.76, green: 0.84, blue: 0.84),
                         Color(red: 0.84, green: 0.90, blue: 0.90)],
                startPoint: .top, endPoint: .bottom
            ))
            .overlay(panel.strokeBorder(.black.opacity(0.23), lineWidth: 1))
            .overlay(alignment: .top) {
                LinearGradient(colors: [.black.opacity(0.10), .clear], startPoint: .top, endPoint: .bottom)
                    .frame(height: 7)
            }
            .clipShape(panel)
        }
        .padding(6)
        .background(.primary.opacity(0.075), in: bezel)
        .overlay(bezel.strokeBorder(.white.opacity(0.32), lineWidth: 1))
    }

    // Seven beveled electrodes, clockwise from the top, then the middle.
    // The tips are separated even at the junctions between three electrodes.
    private static let segments: [Path] = [
        polygon([(2, 2), (4, 0), (32, 0), (34, 2), (28, 8), (8, 8)]),
        polygon([(35, 3), (36, 5), (36, 45), (32, 49), (28, 45), (28, 10)]),
        polygon([(32, 51), (36, 55), (36, 95), (35, 97), (28, 90), (28, 55)]),
        polygon([(2, 98), (8, 92), (28, 92), (34, 98), (32, 100), (4, 100)]),
        polygon([(0, 55), (4, 51), (8, 55), (8, 90), (1, 97), (0, 95)]),
        polygon([(0, 5), (1, 3), (8, 10), (8, 45), (4, 49), (0, 45)]),
        polygon([(5, 50), (9, 46), (27, 46), (31, 50), (27, 54), (9, 54)])
    ]

    private static let masks: [Character: Int] = [
        "0": 0x3F, "1": 0x06, "2": 0x5B, "3": 0x4F, "4": 0x66,
        "5": 0x6D, "6": 0x7D, "7": 0x07, "8": 0x7F, "9": 0x6F,
        "E": 0x79, "-": 0x40, "r": 0x50
    ]

    private static func polygon(_ points: [(CGFloat, CGFloat)]) -> Path {
        var path = Path()
        path.addLines(points.map { CGPoint(x: $0.0, y: $0.1) })
        path.closeSubpath()
        return path
    }

    private static func draw(_ text: String, in context: inout GraphicsContext,
                             size: CGSize, color: Color) {
        let count = text.filter { $0 != "." }.count
        let integerCount = text.prefix(while: { $0.isNumber }).count
        let pitch: CGFloat = 46
        // Keep a stable eight-position screen, then shrink uniformly for longer results.
        let scale = min(size.height / 118, size.width / (CGFloat(max(8, count)) * pitch + 4))
        guard scale > 0 else { return }
        context.translateBy(x: size.width - (CGFloat(count) * pitch + 4) * scale,
                            y: (size.height - 118 * scale) / 2 + 9 * scale)
        context.scaleBy(x: scale, y: scale)
        var column = 0
        for character in text {
            if character == "." {
                let dot = CGRect(x: -10, y: 98, width: 10, height: 10)
                context.fill(Path(ellipseIn: dot), with: .color(color))
                continue
            }
            if column > 0, column < integerCount, (integerCount - column).isMultiple(of: 3) {
                let tick = polygon([(-4, -7), (2, -7), (-3, 8), (-6, 8)])
                context.fill(tick, with: .color(color))
            }
            var digit = context
            digit.concatenate(CGAffineTransform(a: 1, b: 0, c: -0.055, d: 1, tx: 5.5, ty: 0))
            let mask = masks[character] ?? 0
            for (index, segment) in segments.enumerated() where mask & (1 << index) != 0 {
                digit.fill(segment, with: .color(color))
            }
            context.translateBy(x: pitch, y: 0)
            column += 1
        }
    }
}
