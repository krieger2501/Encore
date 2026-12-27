import SwiftUI

/// A weight stack with the yellow pin, the mark of the app.
struct StackMark: View {
    var isOnDark = false

    var body: some View {
        Canvas { context, size in
            let gap = size.height * 0.05
            let plate = (size.height - 4 * gap) / 5
            for index in 0..<5 {
                let y = CGFloat(index) * (plate + gap)
                let rect = CGRect(x: 0, y: y, width: size.width * 0.72, height: plate)
                context.fill(
                    Path(roundedRect: rect, cornerRadius: plate * 0.2),
                    with: .color(index < 3 ? (isOnDark ? Palette.steel : Palette.ink) : (isOnDark ? Palette.quiet : Palette.steel)))
            }
            let y = 2 * (plate + gap) + plate / 2
            let pin = CGRect(x: size.width * 0.5, y: y - plate * 0.16, width: size.width * 0.36, height: plate * 0.32)
            let knob = CGRect(x: size.width * 0.82, y: y - plate * 0.4, width: plate * 0.8, height: plate * 0.8)
            context.fill(Path(pin), with: .color(Palette.pin))
            context.fill(Path(ellipseIn: knob), with: .color(Palette.pin))
        }
        .accessibilityHidden(true)
    }
}
