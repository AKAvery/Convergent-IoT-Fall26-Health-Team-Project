import SwiftUI

/// The Live radar (design-refs/Halo-Live): a dark disc with rings and a crosshair, a cyan cone
/// straight ahead, a coloured glow on the rim toward each sound, and a circled icon plus a dot for
/// each one. Direction 0 is up (in front of the wearer), 90 is right.
struct RadarDial: View {
    var cues: [SoundCue]
    var compact = false

    var body: some View {
        GeometryReader { geo in
            let size = min(geo.size.width, geo.size.height)
            let r = size / 2
            let c = CGPoint(x: geo.size.width / 2, y: geo.size.height / 2)
            let iconSize: CGFloat = compact ? 26 : 38
            ZStack {
                Circle().fill(RadialGradient(colors: [Theme.radar.opacity(0.10), .black.opacity(0)],
                                             center: .center, startRadius: 0, endRadius: r))
                    .background(Circle().fill(Theme.background))
                    .frame(width: size, height: size).position(c)
                Circle().stroke(Theme.radar.opacity(0.55), lineWidth: 2).frame(width: size, height: size).position(c)
                ForEach([0.75, 0.5, 0.25], id: \.self) { f in
                    Circle().stroke(Theme.line, lineWidth: 1).frame(width: size * f, height: size * f).position(c)
                }
                Path { p in
                    p.move(to: CGPoint(x: c.x, y: c.y - r)); p.addLine(to: CGPoint(x: c.x, y: c.y + r))
                    p.move(to: CGPoint(x: c.x - r, y: c.y)); p.addLine(to: CGPoint(x: c.x + r, y: c.y))
                }
                .stroke(Theme.line, lineWidth: 1)

                // Forward cone.
                RadarCone()
                    .fill(LinearGradient(colors: [Theme.radar.opacity(0.55), Theme.radar.opacity(0)],
                                         startPoint: .bottom, endPoint: .top))
                    .frame(width: size, height: size / 2)
                    .position(x: c.x, y: c.y - r / 2)

                // Rim glow toward each sound.
                ForEach(cues) { cue in
                    CueArc(color: cue.group.color, azimuthDeg: cue.azimuthDeg, radius: r * 0.98,
                           width: r * 0.10, spanDeg: 45)
                        .blur(radius: r * 0.05)
                        .mask(Circle().frame(width: size, height: size))
                        .position(c)
                }

                // Dot + circled icon.
                ForEach(cues) { cue in
                    let dot = CueDirection.point(c, r * 0.50, cue.azimuthDeg)
                    let icon = CueDirection.point(c, r * 0.62, cue.azimuthDeg)
                    Circle().fill(cue.group.color).frame(width: compact ? 5 : 8, height: compact ? 5 : 8)
                        .position(dot)
                    Image(systemName: cue.symbol)
                        .font(.system(size: iconSize * 0.42, weight: .semibold))
                        .foregroundStyle(cue.group.color)
                        .frame(width: iconSize, height: iconSize)
                        .background(Circle().fill(Theme.background))
                        .overlay(Circle().stroke(cue.group.color, lineWidth: 2))
                        .position(icon)
                }

                Image(systemName: "location.north.fill")
                    .font(.system(size: r * 0.12, weight: .semibold))
                    .foregroundStyle(Theme.text)
                    .frame(width: r * 0.30, height: r * 0.30)
                    .background(Circle().fill(Theme.background))
                    .overlay(Circle().stroke(Theme.radar, lineWidth: 2))
                    .shadow(color: Theme.radar.opacity(0.6), radius: 8)
                    .position(c)
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(cues.isEmpty ? "No sounds right now"
                            : cues.map { "\($0.title), \($0.direction)" }.joined(separator: "; "))
    }
}

/// A wedge ±25° wide from the bottom-centre of its frame up to the top edge.
struct RadarCone: Shape {
    func path(in rect: CGRect) -> Path {
        var p = Path()
        let apex = CGPoint(x: rect.midX, y: rect.maxY)
        let reach = rect.height
        let half = 25.0 * .pi / 180
        p.move(to: apex)
        p.addLine(to: CGPoint(x: apex.x - reach * tan(half), y: apex.y - reach))
        p.addLine(to: CGPoint(x: apex.x + reach * tan(half), y: apex.y - reach))
        p.closeSubpath()
        return p
    }
}
