import SwiftUI

/// A small circular progress indicator with "2/5" in the middle.
struct ProgressRing: View {
    let done: Int
    let total: Int
    var size: CGFloat = 48

    private var fraction: Double { total == 0 ? 0 : Double(done) / Double(total) }

    var body: some View {
        ZStack {
            Circle()
                .stroke(Theme.cardBorder, lineWidth: 4)
            Circle()
                .trim(from: 0, to: fraction) // draw only part of the circle's outline
                .stroke(Theme.textPrimary, style: StrokeStyle(lineWidth: 4, lineCap: .round))
                .rotationEffect(.degrees(-90)) // start at 12 o'clock instead of 3 o'clock
                .animation(.smooth(duration: 0.4), value: fraction)
            Text("\(done)/\(total)")
                .font(.caption.weight(.semibold).monospacedDigit())
                .foregroundStyle(Theme.textPrimary)
        }
        .frame(width: size, height: size)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel("\(done) of \(total) stories read")
    }
}

#Preview {
    ProgressRing(done: 2, total: 5)
        .padding()
        .background(Theme.background)
}
