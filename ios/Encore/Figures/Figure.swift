import CoreGraphics
import Foundation

/// Start and end position of an exercise and the equipment around it. The data is in `Figures.json`, for cardio in
/// `CardioFigures.json`.
///
/// All numbers live in a box of about 160 by 120 with the floor at y = 112. Side views look to the right,
/// front views are symmetric around x = 80.
nonisolated struct Figure: Decodable, Sendable {
    enum Perspective: String, Decodable, Sendable {
        case side, front
    }

    /// What is held or moved, besides the lines in `move`.
    enum Load: String, Decodable, Sendable {
        case bell, bells
        /// A plate seen from the side: in the hands, on the back, or a small one on the EZ bar.
        case bar, back, ez
        /// A plate on the hips.
        case hip
        /// The roll of a leg machine: in front of the foot, behind it, or above it when lying.
        case rollFront, rollBack, rollUp
    }

    /// Positions of one moment. The end pose only names what differs from the start.
    struct Pose: Decodable, Sendable {
        // Side view
        var hip: CGPoint?
        /// Degrees from upright, forward is positive.
        var lean: Double?
        var nod: Double?
        var foot: CGPoint?
        var toe: CGPoint?
        /// The far arm and leg, drawn in gray.
        var hand2: CGPoint?
        var foot2: CGPoint?
        var toe2: CGPoint?
        // Front view, measured from the middle of the body
        var y: Double?
        var el: CGPoint?
        var kn: CGPoint?
        /// How far both arms swing to one side.
        var turn: Double?
        /// The resting arm when only one works.
        var other: [CGPoint]?
        // Both
        var hand: CGPoint?
    }

    /// A fixed point, or one that follows a part of the body.
    enum Anchor: Decodable, Sendable {
        case fixed(CGPoint)
        case follows(String, CGVector)

        init(from decoder: any Decoder) throws {
            var values = try decoder.unkeyedContainer()
            if let part = try? values.decode(String.self) {
                self = .follows(part, CGVector(dx: try values.decode(Double.self), dy: try values.decode(Double.self)))
            } else {
                self = .fixed(CGPoint(x: try values.decode(Double.self), y: try values.decode(Double.self)))
            }
        }
    }

    var view: Perspective
    /// x, y, width and height of the visible part.
    var box: [Double]
    var a: Pose
    var b: Pose
    var load: Load?
    /// Which way elbow and knee bend: 1 or -1.
    var elbow: Double?
    var knee: Double?
    /// Only the right arm works.
    var one: Bool?
    /// Degrees the whole body leans to the side.
    var tilt: Double?
    var pads: [[CGPoint]]?
    var frame: [[CGPoint]]?
    /// Circles of the equipment: the middle and the radius.
    var wheels: [[Double]]?
    var move: [[Anchor]]?

    var bounds: CGRect { CGRect(x: box[0], y: box[1], width: box[2], height: box[3]) }

    /// By the ID of the exercise.
    static let all = read("Figures")
    /// By the raw value of the `CardioKind`. They only have a start position.
    static let cardio = read("CardioFigures")

    private static func read(_ file: String) -> [String: Figure] {
        guard let url = Bundle.main.url(forResource: file, withExtension: "json"),
            let data = try? Data(contentsOf: url)
        else { return [:] }
        do {
            return try JSONDecoder().decode([String: Figure].self, from: data)
        } catch {
            assertionFailure("\(file).json: \(error)")
            return [:]
        }
    }

    /// The same on a treadmill that rises towards the front. Everything on it moves up, the floor stays.
    ///
    /// - Parameter incline: 0.1 is ten percent.
    func rising(by incline: Double) -> Figure {
        let (back, floor) = (36.0, 110.0)
        func up(_ point: CGPoint) -> CGPoint {
            guard point.y < floor else { return point }
            return CGPoint(x: point.x, y: point.y - max(0, point.x - back) * incline)
        }
        func up(_ anchor: Anchor) -> Anchor {
            guard case .fixed(let point) = anchor else { return anchor }
            return .fixed(up(point))
        }
        var figure = self
        figure.a.hip = a.hip.map(up)
        figure.a.hand = a.hand.map(up)
        figure.a.hand2 = a.hand2.map(up)
        figure.a.foot = a.foot.map(up)
        figure.a.foot2 = a.foot2.map(up)
        figure.pads = pads?.map { $0.map(up) }
        figure.frame = frame?.map { $0.map(up) }
        figure.move = move?.map { $0.map(up) }
        return figure
    }
}
