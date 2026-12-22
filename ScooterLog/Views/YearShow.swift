import SwiftUI

// The entrance of the yearly recap pop-up (build 32): title bouncing in, Filippo riding across while the km count
// up, confetti when he arrives, and rows that spring in as they are scrolled to. Everything here respects
// `Motion.enabled`: with animations off the recap simply appears complete.

/// Springs a block up into place when `shown` becomes true. With `shown` always true it does nothing.
struct RiseIn: ViewModifier {
    var shown: Bool
    var delay: Double = 0
    var from: CGFloat = 54
    var scale: CGFloat = 1

    func body(content: Content) -> some View {
        content
            .offset(y: shown ? 0 : from)
            .scaleEffect(shown ? 1 : scale)
            .opacity(shown ? 1 : 0)
            // Same spring as the tab cascade.
            .animation(Motion.enabled ? .spring(response: 0.5, dampingFraction: 0.5).delay(delay) : nil, value: shown)
    }
}

/// Tells its content when it has been scrolled into view (and `ready` is true). Stays true from then on.
/// With `active` false (year page, shared image) it is true from the start.
struct Reveal<Content: View>: View {
    var active: Bool
    var ready: Bool
    @ViewBuilder var content: (Bool) -> Content
    @State private var seen = false

    var body: some View {
        content(!active || (seen && ready))
            .background {
                if active {
                    GeometryReader { g in
                        // The pinned buttons cover about the last 170 pt of the sheet.
                        Color.clear.onChange(of: g.frame(in: .global).minY < UIScreen.main.bounds.height - 170, initial: true) { _, near in
                            if near { seen = true }
                        }
                    }
                }
            }
    }
}

/// How far the entrance has got. The default is "everything in place", used by the year page and the shared image.
struct YearStage {
    /// True only in the pop-up, with animations on.
    var animated = false
    /// Draw Filippo's road under the km (pop-up and shared image).
    var road = false
    var headIn = true
    var rideStart: Date? = nil
    var arrived = true
    var pop = false
    static let rideTime = 1.9
}

/// Filippo on his road: `progress` 0 is off the left edge, 1 is parked at the right end.
struct RideRoad: View {
    @Environment(\.appAccent) private var accent
    var progress: Double
    /// Seconds since he set off, for the small rattle. 0 = standing still.
    var elapsed: Double = 0

    private let scooter: CGFloat = 52

    var body: some View {
        GeometryReader { g in
            let w = g.size.width
            // He starts a little beyond the 16 pt page margin, so he comes in from outside the screen.
            let x = -(scooter + Space.s2) + (w + Space.s2) * CGFloat(progress)
            let moving = progress > 0 && progress < 1
            // Leans back while pulling away.
            let lean = moving && progress < 0.46 ? -7 * sin(Double.pi * min(1, progress * 2.2)) : 0
            let rattle = moving ? CGFloat(sin(elapsed * 26)) * 0.8 : 0
            ZStack(alignment: .bottomLeading) {
                Capsule().fill(Theme.line).frame(width: w, height: 2)
                Capsule().fill(accent).frame(width: max(0, x + scooter / 2), height: 2)
                ScooterIcon(width: scooter)
                    .foregroundStyle(accent)
                    .rotationEffect(.degrees(lean), anchor: .bottomLeading)
                    .offset(x: x, y: -1 + rattle)
            }
            .frame(width: w, height: g.size.height, alignment: .bottomLeading)
        }
        .frame(height: 44)
        .accessibilityHidden(true)
    }
}

// MARK: - Confetti

/// The pieces in the air. A plain class: the canvas moves them along at every frame.
final class ConfettiField {
    struct Piece {
        var x: Double, y: Double, vx: Double, vy: Double
        var turn: Double, spin: Double
        let size: Double, phase: Double
        let color: Int
        /// 0 strip, 1 dot, 2 small scooter.
        let kind: Int
        var life = 0.0
    }
    static let lifetime = 3.6
    private(set) var pieces: [Piece] = []
    /// Bursts asked for and not yet thrown (the size is only known while drawing).
    var pending = 0
    private var last: Date? = nil

    func step(to now: Date, size: CGSize) {
        let dt = min(0.033, max(0, last.map { now.timeIntervalSince($0) } ?? 0))
        last = now
        while pending > 0 {
            throwBurst(size)
            pending -= 1
        }
        let drag = exp(-1.9 * dt)
        for i in pieces.indices {
            var p = pieces[i]
            p.life += dt
            p.vx *= drag
            p.vy = min((p.vy + 900 * dt) * drag, 230)
            p.x += (p.vx + sin(p.life * 4 + p.phase) * 32) * dt
            p.y += p.vy * dt
            p.turn += p.spin * dt
            pieces[i] = p
        }
        pieces.removeAll { $0.life > Self.lifetime || $0.y > Double(size.height) + 30 }
    }

    /// From both edges, a little above the middle, up and inwards.
    private func throwBurst(_ size: CGSize) {
        for i in 0..<110 {
            let right = i % 2 == 1
            let angle = (right ? -1.0 : 1.0) * Double.random(in: 0.25...1)
            let speed = Double.random(in: 520...1080)
            pieces.append(Piece(
                x: right ? Double(size.width) + 6 : -6, y: Double(size.height) * 0.42,
                vx: sin(angle) * speed * Double.random(in: 0.55...1.05), vy: -cos(angle) * speed,
                turn: Double.random(in: 0...6), spin: Double.random(in: -6...6),
                size: Double.random(in: 6...12), phase: Double.random(in: 0...6),
                color: i % 6, kind: i % 11 == 0 ? 2 : (i % 4 == 0 ? 1 : 0)))
        }
    }
}

enum ConfettiPaint {
    /// Only the app's own colours; the accent is the one chosen in Settings.
    static func colors(_ accent: Color) -> [Color] {
        [accent, Theme.ink, accent.opacity(0.6), accent.opacity(0.35), accent, Theme.muted]
    }

    /// Draws one piece around (x, y). `flip` squashes it as it tumbles.
    static func draw(_ ctx: GraphicsContext, kind: Int, x: Double, y: Double, size: Double, turn: Double,
                     flip: Double, color: Color, opacity: Double, scooter: GraphicsContext.ResolvedImage) {
        var c = ctx
        c.opacity = opacity
        c.translateBy(x: CGFloat(x), y: CGFloat(y))
        if kind == 2 {
            c.rotate(by: .radians(sin(turn) * 0.5))
            var img = scooter
            img.shading = .color(color)
            c.draw(img, in: CGRect(x: -11, y: -8, width: 22, height: 16))
            return
        }
        c.rotate(by: .radians(turn))
        c.scaleBy(x: 1, y: CGFloat(flip))
        let s = CGFloat(size)
        if kind == 1 {
            c.fill(Path(ellipseIn: CGRect(x: -s * 0.42, y: -s * 0.42, width: s * 0.84, height: s * 0.84)), with: .color(color))
        } else {
            c.fill(Path(CGRect(x: -s / 2, y: -s * 0.3, width: s, height: s * 0.6)), with: .color(color))
        }
    }
}

/// Throws confetti over everything each time `bursts` goes up. Costs nothing while no piece is in the air.
struct ConfettiView: View {
    @Environment(\.appAccent) private var accent
    let bursts: Int
    @State private var field = ConfettiField()
    @State private var running = false
    /// Counts the bursts, so an earlier one never stops the canvas while a later one is still falling.
    @State private var token = 0

    var body: some View {
        TimelineView(.animation(minimumInterval: nil, paused: !running)) { timeline in
            Canvas { ctx, size in
                field.step(to: timeline.date, size: size)
                let colors = ConfettiPaint.colors(accent)
                let scooter = ctx.resolve(Image("Scooter").renderingMode(.template))
                for p in field.pieces {
                    ConfettiPaint.draw(ctx, kind: p.kind, x: p.x, y: p.y, size: p.size, turn: p.turn,
                                       flip: cos(p.life * 7 + p.phase), color: colors[p.color],
                                       opacity: max(0, min(1, (ConfettiField.lifetime - p.life) * 1.6)), scooter: scooter)
                }
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
        .onChange(of: bursts) { _, _ in
            field.pending += 1
            running = true
            token += 1
            let mine = token
            DispatchQueue.main.asyncAfter(deadline: .now() + ConfettiField.lifetime + 0.4) {
                if token == mine { running = false }
            }
        }
    }
}

/// A few pieces lying still in the top right corner of the shared image, always in the same places.
struct StillConfetti: View {
    @Environment(\.appAccent) private var accent

    var body: some View {
        Canvas { ctx, _ in
            let colors = ConfettiPaint.colors(accent)
            let scooter = ctx.resolve(Image("Scooter").renderingMode(.template))
            var seed: UInt64 = 7
            func next() -> Double {
                seed = (seed * 16807) % 2147483647
                return Double(seed) / 2147483647
            }
            for i in 0..<46 {
                let x = 172 + next() * 183
                let y = 8 + next() * 52 + (x > 300 ? next() * 130 : 0)
                ConfettiPaint.draw(ctx, kind: i % 9 == 4 ? 2 : (i % 4 == 0 ? 1 : 0), x: x, y: y, size: 6 + next() * 3,
                                   turn: next() * 6, flip: 0.4 + next() * 0.6, color: colors[i % 6], opacity: 1, scooter: scooter)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
