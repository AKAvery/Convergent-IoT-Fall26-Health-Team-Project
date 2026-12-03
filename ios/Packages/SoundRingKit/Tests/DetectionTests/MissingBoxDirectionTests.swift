import Foundation
import Testing
@testable import Detection
import Input
import Models

/// Direction when only some boxes are connected (RIGHT not built yet, a box out of battery).
/// Body-shadow model from StreamSwitchingScenarioTests.talker, extended to any angle: the box
/// facing the sound hears it at `db`, a side box `side` dB less, the far box `far` dB less,
/// linear in between.

private func gain(box: BoxPosition, sourceDeg: Float, db: Float, side: Float, far: Float) -> Float {
    let d = Azimuth.difference(box.facingDeg, sourceDeg)
    return d <= 90 ? db - side * d / 90 : db - side - (far - side) * (d - 90) / 90
}

/// Every reporting box at -60 dBFS for 5 s, then the sound. Boxes not in `boxes` never report.
private func tracker(boxes: [BoxPosition], sourceDeg: Float, db: Float = 20,
                     side: Float = 5, far: Float = 8,
                     config: DirectionConfig = DirectionConfig()) -> (DirectionTracker, Double) {
    var d = DirectionTracker(config: config)
    for k in 0..<53 {
        let t = Double(k) / 10
        for b in boxes {
            let above = k < 50 ? 0 : gain(box: b, sourceDeg: sourceDeg, db: db, side: side, far: far)
            d.add(BoxLevel(box: b, seq: UInt16(k), receivedAt: Date(), peakDbfs: -60 + above, clipped: false), at: t)
        }
    }
    return (d, 5.2)
}

private let boxSets: [(String, [BoxPosition])] = [
    ("all 4", [.front, .right, .back, .left]),
    ("no RIGHT", [.front, .back, .left]),
    ("no LEFT", [.front, .right, .back]),
    ("no FRONT", [.right, .back, .left]),
    ("no BACK", [.front, .right, .left]),
    ("FRONT+BACK", [.front, .back]),
    ("FRONT+LEFT", [.front, .left]),
    ("BACK+LEFT", [.back, .left]),
]

private let sources: [Float] = [0, 45, 90, 135, 180, 225, 270, 315]

/// Measured 2026-12-02 with the blend for every box set (side -5/far -8 dB): all 4 boxes 0° error,
/// but any 3-box set up to 180° (no RIGHT: a sound from the right pointed left), mean 76°;
/// snapping to the loudest box: max 90°, mean 34°. Two boxes: blend max 180°, snap 135°.
/// So with a box missing the arrow snaps; with all 4 it still blends.
@Suite struct MissingBoxDirectionTests {
    @Test(arguments: [(Float(5), Float(8)), (10, 16)])
    func allFourBoxesStillBlend(side: Float, far: Float) throws {
        for s in sources {
            let (d, t) = tracker(boxes: boxSets[0].1, sourceDeg: s, side: side, far: far)
            #expect(Azimuth.difference(try #require(d.azimuth(at: t)), s) < 0.5)
        }
    }

    @Test(arguments: [(Float(5), Float(8)), (10, 16)])
    func aMissingBoxSnapsToTheLoudestBox(side: Float, far: Float) throws {
        for (name, boxes) in boxSets.dropFirst() {
            for s in sources {
                let (d, t) = tracker(boxes: boxes, sourceDeg: s, side: side, far: far)
                let az = try #require(d.azimuth(at: t))
                // The loudest box, or any box tied with it (a sound exactly between two boxes).
                let top = try #require(d.loudestBox(at: t)).db
                let tied = boxes.filter { abs((d.loudness($0, at: t) ?? -99) - top) < 0.01 }
                #expect(tied.map(\.facingDeg).contains(az), "\(name), sound at \(s)°")
                // Never the opposite side: off by at most the gap to the nearest box present.
                let nearest = boxes.map { Azimuth.difference($0.facingDeg, s) }.min()!
                #expect(Azimuth.difference(az, s) <= max(90, nearest), "\(name), sound at \(s)°")
            }
        }
    }

    /// The regression this fixes: no RIGHT box, a sound from the right must not point left.
    @Test func noRightBoxSoundFromTheRightDoesNotPointLeft() throws {
        let (d, t) = tracker(boxes: [.front, .back, .left], sourceDeg: 90)
        #expect(Azimuth.difference(try #require(d.azimuth(at: t)), 270) >= 90)
    }

    @Test func cardinalOnlySnapsWithAllFourBoxes() throws {
        var c = DirectionConfig()
        c.cardinalOnly = true
        let (d, t) = tracker(boxes: boxSets[0].1, sourceDeg: 30, config: c)
        #expect(try #require(d.azimuth(at: t)) == 0)
        let (d2, t2) = tracker(boxes: boxSets[0].1, sourceDeg: 120, config: c)
        #expect(try #require(d2.azimuth(at: t2)) == 90)
    }

    /// Per-sound arrows (all-boxes mode) snap the same way: to the box with the strongest pull.
    @Test func classDirectionSnapsWhenABoxIsMissing() throws {
        let (d, t) = tracker(boxes: [.front, .back, .left], sourceDeg: 225)
        let even: [BoxPosition: Float] = [.front: 1, .back: 1, .left: 1]
        let r = d.classDirection(evidence: even, at: t)
        #expect(try #require(r.azimuthDeg) == 180 || r.azimuthDeg == 270)
        // Only LEFT heard this sound: its arrow is LEFT even though BACK is as loud.
        let leftOnly = d.classDirection(evidence: [.left: 1], at: t)
        #expect(leftOnly.azimuthDeg == 270)
    }
}

@Suite struct MissingBoxDirectionExperiment {
    /// Prints, per box set and source direction, the arrow error of `azimuth` (blend, or snap when
    /// a box is missing) and of snapping to the loudest box. Measurement only, no assertions.
    @Test(arguments: [(Float(5), Float(8)), (10, 16)])
    func table(side: Float, far: Float) {
        var out = "\nshadow side -\(side) dB, far -\(far) dB.  cells: azimuth error / snap error (deg)\n"
        out += "box set      " + sources.map { String(format: "%9.0f°", $0) }.joined() + "   | blend max/mean  snap max/mean\n"
        for (name, boxes) in boxSets {
            var row = name.padding(toLength: 12, withPad: " ", startingAt: 0)
            var be: [Float] = [], se: [Float] = []
            for s in sources {
                let (d, t) = tracker(boxes: boxes, sourceDeg: s, side: side, far: far)
                let blend = d.azimuth(at: t).map { Azimuth.difference($0, s) } ?? .nan
                let snap = d.loudestBox(at: t).map { Azimuth.difference($0.box.facingDeg, s) } ?? .nan
                be.append(blend); se.append(snap)
                row += String(format: "  %3.0f/%3.0f ", blend, snap)
            }
            let mean = { (a: [Float]) in a.reduce(0, +) / Float(a.count) }
            row += String(format: "   | %4.0f / %4.0f    %4.0f / %4.0f", be.max()!, mean(be), se.max()!, mean(se))
            out += row + "\n"
        }
        print(out)
    }
}
