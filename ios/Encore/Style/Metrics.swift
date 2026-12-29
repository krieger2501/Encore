import CoreGraphics

/// Fixed sizes. Spacing uses 2, 4, 6, 8, 12, 16, 20 and 24.
enum Metrics {
    enum Radius {
        static let plate: CGFloat = 4
        static let control: CGFloat = 12
        static let group: CGFloat = 16
        static let card: CGFloat = 20
    }

    enum Height {
        /// The smallest thing a finger has to hit.
        static let touch: CGFloat = 44
        /// Plus and minus while training.
        static let stepper: CGFloat = 56
        /// The line below the sets with the goal or the rest.
        static let note: CGFloat = 64
        static let row: CGFloat = 60
        static let primary: CGFloat = 60
        /// Primary button on training screens, for tired hands.
        static let training: CGFloat = 72
    }

    enum Stack {
        static let plateWidth: CGFloat = 108
        static let width: CGFloat = 148
    }

    static let screenMargin: CGFloat = 20
    static let selectionLine: CGFloat = 3
    /// Plus and minus while training are wider than high, for tired hands.
    static let stepperWidth: CGFloat = 72
    static let iconWidth: CGFloat = 28
    static let menuWidth: CGFloat = 150
    static let chartHeight: CGFloat = 190
    static let sparkHeight: CGFloat = 44
    /// Space next to a large stack for its pin.
    static let pinRoom: CGFloat = 80
}
