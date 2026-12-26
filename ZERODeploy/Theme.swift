import SwiftUI
import UIKit

enum ZeroTheme {
    static let bgOuter       = Color(red: 12/255,  green: 14/255,  blue: 18/255)   // #0C0E12
    static let bgInner       = Color(red: 20/255,  green: 23/255,  blue: 31/255)   // #14171F
    static let bgHover       = Color(red: 30/255,  green: 35/255,  blue: 47/255)   // #1E232F
    static let bgInput       = Color(red: 26/255,  green: 30/255,  blue: 40/255)   // #1A1E28
    static let bgInputActive = Color(red: 32/255,  green: 38/255,  blue: 52/255)   // #202634
    static let bgBtnMuted    = Color(red: 28/255,  green: 33/255,  blue: 44/255)   // #1C212C
    static let bgBtnPrimary  = Color(red: 22/255,  green: 56/255,  blue: 72/255)   // #163848

    static let badgeGreenBg  = Color(red: 18/255,  green: 48/255,  blue: 36/255)   // #123024
    static let badgeCyanBg   = Color(red: 18/255,  green: 44/255,  blue: 56/255)   // #122C38
    static let badgeAmberBg  = Color(red: 54/255,  green: 40/255,  blue: 16/255)   // #362810
    static let badgeRedBg    = Color(red: 58/255,  green: 20/255,  blue: 26/255)   // #3A141A
    static let badgeMutedBg  = Color(red: 28/255,  green: 32/255,  blue: 42/255)   // #1C202A

    static let borderOuter   = Color(red: 54/255,  green: 60/255,  blue: 74/255)   // #363C4A
    static let borderInner   = Color(red: 86/255,  green: 94/255,  blue: 112/255)  // #565E70
    static let hairline      = Color(red: 40/255,  green: 46/255,  blue: 60/255)   // #282E3C
    static let barTrack      = Color(red: 56/255,  green: 63/255,  blue: 80/255)   // #383F50

    static let placeholder   = Color(red: 92/255,  green: 102/255, blue: 122/255)  // #5C667A
    static let textMuted     = Color(red: 118/255, green: 128/255, blue: 148/255)  // #768094
    static let textPrimary   = Color(red: 214/255, green: 221/255, blue: 235/255)  // #D6DDEB
    static let textWhite     = Color(red: 248/255, green: 250/255, blue: 255/255)  // #F8FAFF

    static let cyan          = Color(red: 86/255,  green: 214/255, blue: 248/255)  // #56D6F8
    static let green         = Color(red: 64/255,  green: 232/255, blue: 148/255)  // #40E894
    static let amber         = Color(red: 248/255, green: 192/255, blue: 64/255)   // #F8C040
    static let gold          = Color(red: 234/255, green: 198/255, blue: 112/255)  // #EAC670
    static let red           = Color(red: 248/255, green: 82/255,  blue: 94/255)   // #F8525E
}

enum ZeroHaptics {
    static func light() {
        let gen = UIImpactFeedbackGenerator(style: .light)
        gen.impactOccurred()
    }

    static func medium() {
        let gen = UIImpactFeedbackGenerator(style: .medium)
        gen.impactOccurred()
    }

    static func selection() {
        let gen = UISelectionFeedbackGenerator()
        gen.selectionChanged()
    }

    static func success() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.success)
    }

    static func error() {
        let gen = UINotificationFeedbackGenerator()
        gen.notificationOccurred(.error)
    }
}

struct ZeroScaleButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? 0.972 : 1.0)
            .opacity(configuration.isPressed ? 0.88 : 1.0)
            .animation(.easeOut(duration: 0.12), value: configuration.isPressed)
    }
}

struct LivePulseDot: View {
    let color: Color
    var size: CGFloat = 8
    @State private var pulse = false

    var body: some View {
        Circle()
            .fill(color)
            .frame(width: size, height: size)
            .shadow(color: color.opacity(pulse ? 0.88 : 0.25), radius: pulse ? 5 : 1.5)
            .scaleEffect(pulse ? 1.14 : 0.90)
            .onAppear {
                withAnimation(.easeInOut(duration: 1.1).repeatForever(autoreverses: true)) {
                    pulse = true
                }
            }
    }
}

struct LiveSpinArc: View {
    let color: Color
    var size: CGFloat = 12
    @State private var spin = false

    var body: some View {
        Circle()
            .trim(from: 0.12, to: 0.84)
            .stroke(color, style: StrokeStyle(lineWidth: 2, lineCap: .round))
            .frame(width: size, height: size)
            .rotationEffect(.degrees(spin ? 360 : 0))
            .onAppear {
                withAnimation(.linear(duration: 0.9).repeatForever(autoreverses: false)) {
                    spin = true
                }
            }
    }
}

struct ZeroToastBanner: View {
    let toast: DeployToast

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: iconName)
                .font(.system(size: 12.5))
            Text(toast.message)
                .font(.system(size: 12, weight: .medium, design: .monospaced))
                .lineLimit(2)
        }
        .foregroundColor(fgColor)
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 12)
        .padding(.vertical, 9)
        .background(bgColor)
        .clipShape(RoundedRectangle(cornerRadius: 10, style: .continuous))
    }

    private var fgColor: Color {
        switch toast.kind {
        case .ok:    return ZeroTheme.green
        case .info:  return ZeroTheme.cyan
        case .error: return ZeroTheme.red
        }
    }

    private var bgColor: Color {
        switch toast.kind {
        case .ok:    return ZeroTheme.badgeGreenBg
        case .info:  return ZeroTheme.badgeCyanBg
        case .error: return ZeroTheme.badgeRedBg
        }
    }

    private var iconName: String {
        switch toast.kind {
        case .ok:    return "checkmark.circle.fill"
        case .info:  return "info.circle.fill"
        case .error: return "exclamationmark.circle.fill"
        }
    }
}

struct SmoothProgressBar: View {
    let progress: Double
    let color: Color
    var shimmering: Bool = false

    var body: some View {
        GeometryReader { geo in
            let filledW = max(progress > 0 ? 8 : 0, geo.size.width * CGFloat(min(1, max(0, progress))))
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(ZeroTheme.barTrack.opacity(0.55))
                Capsule()
                    .fill(
                        LinearGradient(
                            colors: [color.opacity(0.75), color],
                            startPoint: .leading,
                            endPoint: .trailing
                        )
                    )
                    .frame(width: filledW)
                    .overlay(
                        Group {
                            if shimmering && filledW > 20 {
                                TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                                    let t = timeline.date.timeIntervalSinceReferenceDate
                                    let phase = CGFloat(t.truncatingRemainder(dividingBy: 1.6) / 1.6)
                                    let beamX = -38 + phase * (filledW + 76)
                                    LinearGradient(
                                        colors: [.clear, Color.white.opacity(0.5), .clear],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                                    .frame(width: 42)
                                    .offset(x: beamX - filledW * 0.5)
                                }
                            }
                        }
                        .clipShape(Capsule())
                    )
                    .animation(.spring(response: 0.35, dampingFraction: 0.85), value: progress)
            }
        }
        .frame(height: 6.5)
    }
}
