import SwiftUI

/// The profile button's screen (design-refs/Halo-Profile): Halo Account, Health, Support.
struct ProfileMenuView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                Text("Profile").haloTitle().padding(.bottom, 6)

                section("Halo Account")
                NavigationLink { ProfileView(initialTab: .edit) } label: {
                    MenuRow(symbol: "person", title: "Create Your Halo Account / Sign In")
                }

                section("Health").padding(.top, 14)
                NavigationLink { HearingProfileView() } label: {
                    MenuRow(symbol: "heart.text.square.fill", title: "Your Hearing Profile")
                }

                section("Support").padding(.top, 14)
                // Not wired up yet: there is no help site, App Store page or version feed.
                MenuRow(symbol: "questionmark.circle", title: "Help and feedback")
                MenuRow(symbol: "star.fill", title: "Rate the app")
                MenuRow(symbol: "arrow.down.app", title: "Version update")
                MenuRow(symbol: "info", title: "About")
            }
            .buttonStyle(.plain)
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .tint(Theme.text)
    }

    private func section(_ title: String) -> some View {
        Text(title).font(.title3)
    }
}

/// design-refs/Halo-Hearing: how loud the surroundings were each day, as a min-to-max bar.
/// The numbers are sample data until the app stores a loudness history.
struct HearingProfileView: View {
    @AppStorage("personalizedTracking") private var tracking = true

    private struct Day: Identifiable { let id: Int; let low: Double; let high: Double }

    /// 21 made-up days that look like the design (a repeatable pattern, not random).
    private let days: [Day] = (0..<21).map { i in
        let mid = 62 + 14 * sin(Double(i) * 0.9) + 6 * cos(Double(i) * 2.1)
        let span = 12 + 10 * abs(sin(Double(i) * 1.7))
        return Day(id: i, low: max(5, mid - span), high: min(98, mid + span))
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                Image(systemName: "heart.text.square.fill")
                    .font(.system(size: 24))
                    .foregroundStyle(Theme.onAccent)
                    .frame(width: 48, height: 48)
                    .background(Circle().fill(Theme.accent))
                Text("Hearing Profile").haloTitle()

                Toggle("Allow personalized tracking", isOn: $tracking)
                    .font(.subheadline)
                    .padding(.horizontal, 16).padding(.vertical, 14)
                    .background(Capsule().fill(Theme.surface))

                Text("Your Recent Surround Sound").font(.title3).padding(.top, 8)
                chart
                    .frame(height: 270)
                    .padding(16)
                    .background(RoundedRectangle(cornerRadius: 28).fill(Theme.surface))
                Text("Sample data: the app doesn\u{2019}t record loudness yet.")
                    .font(.footnote).foregroundStyle(Theme.secondaryText)

                Text("Questions, comments, or concerns about your results?").font(.subheadline).padding(.top, 8)
                Text("Frequently asked questions")
                    .font(Theme.display(17))
                    .padding(.horizontal, 16).padding(.vertical, 18)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 22).fill(Theme.surface))
            }
            .padding(.horizontal, 24)
            .padding(.top, 12)
            .padding(.bottom, 24)
        }
        .background(Theme.background)
        .foregroundStyle(Theme.text)
        .tint(Theme.text)
    }

    private var chart: some View {
        Canvas { ctx, size in
            let left: CGFloat = 40, bottom: CGFloat = 22
            let plot = CGRect(x: left, y: 4, width: size.width - left - 4, height: size.height - bottom - 4)
            func y(_ db: Double) -> CGFloat { plot.maxY - plot.height * CGFloat(db / 100) }

            for db in stride(from: 0, through: 100, by: 10) {
                ctx.draw(Text("\(db) dB").font(.system(size: 8)).foregroundStyle(Theme.text),
                         at: CGPoint(x: left - 6, y: y(Double(db))), anchor: .trailing)
            }
            var axes = Path()
            axes.move(to: CGPoint(x: plot.minX, y: plot.minY)); axes.addLine(to: CGPoint(x: plot.minX, y: plot.maxY))
            axes.addLine(to: CGPoint(x: plot.maxX, y: plot.maxY))
            ctx.stroke(axes, with: .color(Theme.text), lineWidth: 1)

            let step = plot.width / CGFloat(days.count)
            for d in days {
                let x = plot.minX + step * (CGFloat(d.id) + 0.5)
                let bar = Path(roundedRect: CGRect(x: x - 4, y: y(d.high), width: 8, height: y(d.low) - y(d.high)),
                               cornerRadius: 4)
                ctx.fill(bar, with: .color(Theme.text))
            }
            for (i, label) in [(0, "1 FEB"), (6, "7 FEB"), (13, "14 FEB"), (20, "21 FEB")] {
                ctx.draw(Text(label).font(.system(size: 8)).foregroundStyle(Theme.text),
                         at: CGPoint(x: plot.minX + step * (CGFloat(i) + 0.5), y: plot.maxY + 12), anchor: .center)
            }
        }
        .accessibilityLabel("Chart of daily surround sound, from about 30 to 95 decibels")
    }
}
