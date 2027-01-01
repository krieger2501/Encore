import CoreGraphics
import Foundation
import TrainingCore

/// Turns a pose into lines. Arms and legs keep their length, so every moment between start and end looks right.
nonisolated struct FigureRig {
    enum Role {
        case frame, pad, move, farLimb, body, outline, muscle, load, plate, hub
    }

    struct Stroke {
        var points: [CGPoint]
        var width: Double
        var role: Role
        var isFilled = false
    }

    private enum Length {
        static let torso = 40.0, upperArm = 21.0, forearm = 20.0, thigh = 31.0, shin = 31.0
    }

    private(set) var strokes: [Stroke] = []
    private var joints: [String: CGPoint] = [:]
    private var body: [Stroke] = []
    private var far: [Stroke] = []
    private var arms: [[CGPoint]] = []
    private var muscleLines: [[CGPoint]] = []

    /// - Parameter t: 0 is the start, 1 the end of the movement.
    init(_ figure: Figure, muscles: Set<Muscle>, t: Double) {
        let ordered = Muscle.allCases.filter(muscles.contains)
        switch figure.view {
        case .side: buildSide(figure, ordered, t)
        case .front: buildFront(figure, ordered, t)
        }

        let frame = figure.frame ?? [[CGPoint(x: 22, y: 113), CGPoint(x: 138, y: 113)]]
        strokes = frame.map { Stroke(points: $0, width: 5, role: .frame) }
        strokes += (figure.wheels ?? []).map { Stroke(points: circle($0), width: 5, role: .frame) }
        strokes += (figure.pads ?? []).map { Stroke(points: $0, width: 9, role: .pad) }
        strokes += (figure.move ?? []).map { Stroke(points: $0.map(resolve), width: 4, role: .move) }
        strokes += far + body
        for arm in arms {
            strokes.append(Stroke(points: arm, width: 11, role: .outline))
            strokes.append(Stroke(points: arm, width: 8, role: .body))
        }
        strokes += loads(figure, t)
        strokes += muscleLines.map { Stroke(points: $0, width: 6, role: .muscle) }
    }

    // MARK: - Side view

    private mutating func buildSide(_ figure: Figure, _ muscles: [Muscle], _ t: Double) {
        let (a, b) = (figure.a, figure.b)
        let (elbowSide, kneeSide) = (figure.elbow ?? 1, figure.knee ?? -1)
        let hip = mix(a.hip, b.hip, t)
        let lean = mix(a.lean ?? 0, b.lean, t) * .pi / 180
        let nod = lean + mix(a.nod ?? 0, b.nod, t) * .pi / 180
        let shoulder = CGPoint(x: hip.x + sin(lean) * Length.torso, y: hip.y - cos(lean) * Length.torso)
        let head = CGPoint(x: shoulder.x + sin(nod) * 15 + 2 * cos(lean), y: shoulder.y - cos(nod) * 15)
        let hand = reach(from: shoulder, to: mix(a.hand, b.hand, t), Length.upperArm + Length.forearm)
        let foot = reach(from: hip, to: mix(a.foot, b.foot, t), Length.thigh + Length.shin)
        let elbow = bend(shoulder, hand, Length.upperArm, Length.forearm, elbowSide)
        let knee = bend(hip, foot, Length.thigh, Length.shin, kneeSide)
        let toe = mix(a.toe ?? CGPoint(x: 9, y: 3), b.toe, t)
        joints = ["sh": shoulder, "hip": hip, "hand": hand, "el": elbow, "kn": knee, "foot": foot]

        if a.hand2 != nil {
            let hand = mix(a.hand2, b.hand2, t)
            let elbow = bend(shoulder, hand, Length.upperArm, Length.forearm, elbowSide)
            far.append(Stroke(points: [shoulder, elbow, hand], width: 8, role: .farLimb))
        }
        if a.foot2 != nil {
            let foot = reach(from: hip, to: mix(a.foot2, b.foot2, t), Length.thigh + Length.shin)
            let knee = bend(hip, foot, Length.thigh, Length.shin, kneeSide)
            let toe = a.toe2 ?? a.toe ?? CGPoint(x: 9, y: 3)
            joints["foot2"] = foot
            far.append(Stroke(points: [hip, knee], width: 12, role: .farLimb))
            far.append(Stroke(points: [knee, foot, foot + toe], width: 8, role: .farLimb))
        }

        body = [
            Stroke(points: [shoulder, hip], width: 16, role: .body),
            Stroke(points: [head], width: 18, role: .body),
            Stroke(points: [hip, knee], width: 12, role: .body),
            Stroke(points: [knee, foot, foot + toe], width: 8, role: .body),
        ]
        arms = [[shoulder, elbow, hand]]
        muscleLines = muscles.compactMap { muscle in
            switch muscle {
            case .chest: along(shoulder, hip, 0.12, 0.36, -5)
            case .abs: along(shoulder, hip, 0.45, 0.85, -5)
            case .lats: along(shoulder, hip, 0.3, 0.66, 5)
            case .upperBack: along(shoulder, hip, 0.06, 0.34, 5)
            case .lowerBack: along(shoulder, hip, 0.62, 0.95, 5)
            case .frontDelts: along(shoulder, elbow, 0, 0.4, -2 * elbowSide)
            case .sideDelts: along(shoulder, elbow, 0, 0.4, 0)
            case .rearDelts: along(shoulder, elbow, 0, 0.4, 2 * elbowSide)
            case .biceps: along(shoulder, elbow, 0.25, 0.9, -2 * elbowSide)
            case .triceps: along(shoulder, elbow, 0.25, 0.9, 2 * elbowSide)
            case .quads: along(hip, knee, 0.25, 0.85, 3.5 * kneeSide)
            case .hamstrings: along(hip, knee, 0.2, 0.85, -3.5 * kneeSide)
            case .calves: along(knee, foot, 0.12, 0.55, -2.5 * kneeSide)
            case .glutes: [CGPoint(x: hip.x - cos(lean) * 4, y: hip.y - sin(lean) * 4)]
            case .forearms: along(elbow, hand, 0.15, 0.8, 0)
            case .abductors, .adductors: nil
            }
        }
    }

    // MARK: - Front view

    private mutating func buildFront(_ figure: Figure, _ muscles: [Muscle], _ t: Double) {
        let (a, b) = (figure.a, figure.b)
        let y = mix(a.y ?? 40, b.y, t)
        let swing = mix(a.turn ?? 0, b.turn, t)
        let (elbow, hand) = (mix(a.el, b.el, t), mix(a.hand, b.hand, t))
        let (knee, foot) = (mix(a.kn, b.kn, t), mix(a.foot, b.foot, t))
        let worksOneArm = figure.one ?? false
        let resting = a.other ?? [CGPoint(x: 19, y: 54), CGPoint(x: 17, y: 73)]
        let angle = (figure.tilt ?? 0) * .pi / 180

        func turn(_ point: CGPoint) -> CGPoint {
            let (dx, dy) = (point.x - 80, point.y - 110)
            return CGPoint(x: 80 + dx * cos(angle) - dy * sin(angle), y: 110 + dx * sin(angle) + dy * cos(angle))
        }
        func shoulder(_ side: Double) -> CGPoint { CGPoint(x: 80 + side * 15, y: y) }
        func hip(_ side: Double) -> CGPoint { CGPoint(x: 80 + side * 7, y: y + 38) }
        func arm(_ side: Double, _ point: CGPoint) -> CGPoint { CGPoint(x: 80 + swing + side * point.x, y: point.y) }
        func leg(_ side: Double, _ point: CGPoint) -> CGPoint { CGPoint(x: 80 + side * point.x, y: y + 38 + point.y) }

        let torso = [(71.0, 3.0), (89, 3), (85, 36), (75, 36)].map { CGPoint(x: $0.0, y: y + $0.1) }
        body = [
            Stroke(points: torso.map(turn), width: 9, role: .body, isFilled: true),
            Stroke(points: [turn(CGPoint(x: 80, y: y - 17))], width: 18, role: .body),
        ]
        for side in [1.0, -1] {
            body.append(Stroke(points: [hip(side), leg(side, knee)].map(turn), width: 12, role: .body))
        }
        for side in [1.0, -1] {
            body.append(Stroke(points: [leg(side, knee), leg(side, foot)].map(turn), width: 8, role: .body))
        }
        let left = worksOneArm ? resting : [elbow, hand]
        arms = [
            [shoulder(1), arm(1, elbow), arm(1, hand)].map(turn),
            [shoulder(-1), arm(-1, left[0]), arm(-1, left[1])].map(turn),
        ]
        joints = [
            "hand": arms[0][2], "handL": arms[1][2], "el": arms[0][1], "elL": arms[1][1],
            "kn": leg(1, knee), "knL": leg(-1, knee), "foot": leg(1, foot), "footL": leg(-1, foot),
            "mid": CGPoint(x: 80, y: hand.y), "footM": CGPoint(x: 80, y: y + 38 + foot.y),
        ]

        for muscle in muscles {
            for side in worksOneArm ? [1.0] : [1.0, -1] {
                let line: [CGPoint] =
                    switch muscle {
                    case .chest: [CGPoint(x: 80 + side * 5, y: y + 7), CGPoint(x: 80 + side * 11, y: y + 6)]
                    case .lats: [CGPoint(x: 80 + side * 12, y: y + 9), CGPoint(x: 80 + side * 8, y: y + 24)]
                    case .upperBack: [CGPoint(x: 80 + side * 4, y: y + 5), CGPoint(x: 80 + side * 9, y: y + 9)]
                    case .abductors: along(hip(side), leg(side, knee), 0.15, 0.7, -2.5 * side)
                    case .adductors: along(hip(side), leg(side, knee), 0.2, 0.8, 3 * side)
                    case .quads: along(hip(side), leg(side, knee), 0.3, 0.85, 0)
                    case .abs: [CGPoint(x: 80, y: y + 15), CGPoint(x: 80, y: y + 29)]
                    case .glutes: [CGPoint(x: 80 + side * 5, y: y + 36), CGPoint(x: 80 + side * 6, y: y + 37)]
                    case .biceps, .triceps: along(shoulder(side), arm(side, elbow), 0.3, 0.9, 0)
                    default: along(shoulder(side), arm(side, elbow), 0, 0.42, 0)
                    }
                muscleLines.append(line.map(turn))
            }
        }
    }

    // MARK: - Equipment

    private func circle(_ wheel: [Double]) -> [CGPoint] {
        (0...32).map { step in
            let angle = Double(step) / 16 * .pi
            return CGPoint(x: wheel[0] + wheel[2] * cos(angle), y: wheel[1] + wheel[2] * sin(angle))
        }
    }

    private func resolve(_ anchor: Figure.Anchor) -> CGPoint {
        switch anchor {
        case .fixed(let point): return point
        case .follows(let part, let offset):
            let joint = joints[part] ?? .zero
            return CGPoint(x: joint.x + offset.dx, y: joint.y + offset.dy)
        }
    }

    private func loads(_ figure: Figure, _ t: Double) -> [Stroke] {
        let (hand, foot) = (joints["hand"] ?? .zero, joints["foot"] ?? .zero)
        func roll(_ dx: Double, _ dy: Double) -> [Stroke] {
            [Stroke(points: [CGPoint(x: foot.x + dx, y: foot.y + dy)], width: 9, role: .load)]
        }
        func plate(at point: CGPoint, _ width: Double) -> [Stroke] {
            [Stroke(points: [point], width: width, role: .plate), Stroke(points: [point], width: 5, role: .hub)]
        }
        switch figure.load {
        case nil: return []
        case .bell: return [Stroke(points: [hand], width: 15, role: .load)]
        case .bells: return [hand, joints["handL"] ?? hand].map { Stroke(points: [$0], width: 15, role: .load) }
        case .bar: return plate(at: hand, 34)
        case .ez: return plate(at: hand, 24)
        case .back:
            let shoulder = joints["sh"] ?? .zero
            return plate(at: CGPoint(x: shoulder.x - 7, y: shoulder.y - 3), 34)
        case .hip:
            let hip = joints["hip"] ?? .zero
            return plate(at: CGPoint(x: hip.x + 5, y: hip.y - 12), 34)
        case .rollFront: return roll(4 - 8 * t, -7)
        case .rollBack: return roll(-2 - 4 * t, 6 - 10 * t)
        case .rollUp: return roll(2 - 9 * t, -8 + 4 * t)
        }
    }

    // MARK: - Geometry

    private func mix(_ a: Double, _ b: Double?, _ t: Double) -> Double {
        a + ((b ?? a) - a) * t
    }

    private func mix(_ a: CGPoint?, _ b: CGPoint?, _ t: Double) -> CGPoint {
        let a = a ?? .zero
        let b = b ?? a
        return CGPoint(x: a.x + (b.x - a.x) * t, y: a.y + (b.y - a.y) * t)
    }

    /// Moves a point that is too far away onto the edge of what the limb can reach.
    private func reach(from start: CGPoint, to end: CGPoint, _ length: Double) -> CGPoint {
        let (dx, dy) = (end.x - start.x, end.y - start.y)
        let distance = hypot(dx, dy)
        let longest = length - 0.1
        guard distance > longest else { return end }
        return CGPoint(x: start.x + dx * longest / distance, y: start.y + dy * longest / distance)
    }

    /// Where elbow or knee sits when both ends are known.
    private func bend(_ start: CGPoint, _ end: CGPoint, _ first: Double, _ second: Double, _ side: Double) -> CGPoint {
        let (dx, dy) = (end.x - start.x, end.y - start.y)
        let length = max(hypot(dx, dy), 0.01)
        let distance = min(length, first + second - 0.1)
        let forward = (first * first - second * second + distance * distance) / (2 * distance)
        let aside = max(0, first * first - forward * forward).squareRoot() * side
        return CGPoint(
            x: start.x + dx / length * forward - dy / length * aside,
            y: start.y + dy / length * forward + dx / length * aside)
    }

    /// A line along a limb, moved to one side of it.
    private func along(
        _ start: CGPoint, _ end: CGPoint, _ from: Double, _ to: Double, _ offset: Double
    ) -> [CGPoint] {
        let (dx, dy) = (end.x - start.x, end.y - start.y)
        let length = max(hypot(dx, dy), 0.01)
        let (ox, oy) = (-dy / length * offset, dx / length * offset)
        return [from, to].map { CGPoint(x: start.x + dx * $0 + ox, y: start.y + dy * $0 + oy) }
    }
}

extension CGPoint {
    nonisolated fileprivate static func + (lhs: CGPoint, rhs: CGPoint) -> CGPoint {
        CGPoint(x: lhs.x + rhs.x, y: lhs.y + rhs.y)
    }
}
