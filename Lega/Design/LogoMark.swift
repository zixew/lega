import SwiftUI

/// Lega mark: an open ring (space freed), an L stem, one lime dot leaving the gap.
struct LogoMark: View {
    var size: CGFloat = 44

    var body: some View {
        let s = size / 512
        ZStack {
            RoundedRectangle(cornerRadius: 115 * s, style: .continuous)
                .fill(Color(red: 0.063, green: 0.137, blue: 0.122))
            Circle()
                .trim(from: 0.052, to: 0.883)
                .stroke(Color(red: 0.953, green: 0.937, blue: 0.894), style: StrokeStyle(lineWidth: 44 * s, lineCap: .round))
                .frame(width: 260 * s, height: 260 * s)
            Path { p in
                p.move(to: CGPoint(x: 232 * s, y: 190 * s))
                p.addLine(to: CGPoint(x: 232 * s, y: 300 * s))
                p.addLine(to: CGPoint(x: 312 * s, y: 300 * s))
            }
            .stroke(Color(red: 0.953, green: 0.937, blue: 0.894), style: StrokeStyle(lineWidth: 44 * s, lineCap: .round, lineJoin: .round))
            Circle()
                .fill(Lega.lime)
                .frame(width: 68 * s, height: 68 * s)
                .position(x: 392 * s, y: 120 * s)
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }
}
