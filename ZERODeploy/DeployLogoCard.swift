import SwiftUI

struct DeployLogoCard: View {
    private static let matrix: [String] = [
        "1111111..1111111..1111110..01111110",
        "0000011..1100000..1100011..11000011",
        "0000110..1100000..1100011..11000011",
        "0001100..1111110..1111110..11000011",
        "0011000..1100000..1100110..11000011",
        "0110000..1100000..1100011..11000011",
        "1111111..1111111..1100011..01111110"
    ]

    var body: some View {
        VStack(spacing: 0) {
            TimelineView(.animation(minimumInterval: 1.0 / 60.0)) { timeline in
                let t = timeline.date.timeIntervalSinceReferenceDate
                Canvas { context, size in
                    drawDotLogo(context: &context, size: size, time: t)
                }
                .frame(height: 54)
                .padding(.horizontal, 20)
                .padding(.top, 13)
                .padding(.bottom, 10)
            }

            Rectangle()
                .fill(ZeroTheme.hairline)
                .frame(height: 1)
                .padding(.horizontal, 14)

            HStack(spacing: 5) {
                Text("ZERO")
                    .fontWeight(.bold)
                    .foregroundColor(ZeroTheme.textWhite)
                Text("DEPLOY")
                    .fontWeight(.bold)
                    .foregroundColor(ZeroTheme.cyan)
                Text("· GitHub · Render · Neon · IPA · TXT")
                    .foregroundColor(ZeroTheme.textMuted)
            }
            .font(.system(size: 11, design: .monospaced))
            .lineLimit(1)
            .minimumScaleFactor(0.85)
            .padding(.vertical, 8)
            .padding(.horizontal, 12)
        }
        .background(ZeroTheme.bgInner)
        .clipShape(RoundedRectangle(cornerRadius: 15, style: .continuous))
        .overlay(
            RoundedRectangle(cornerRadius: 15, style: .continuous)
                .stroke(ZeroTheme.borderInner.opacity(0.65), lineWidth: 1)
        )
    }

    private func drawDotLogo(context: inout GraphicsContext, size: CGSize, time: TimeInterval) {
        let rows = Self.matrix.count
        guard rows > 0 else { return }
        let cols = Self.matrix[0].count
        guard cols > 0 else { return }

        let pitch = min(size.width / CGFloat(cols), size.height / CGFloat(rows))
        let totalW = pitch * CGFloat(cols)
        let totalH = pitch * CGFloat(rows)
        let originX = (size.width - totalW) * 0.5
        let originY = (size.height - totalH) * 0.5
        let dotD = max(2.2, pitch * 0.68)

        let cycle = time.truncatingRemainder(dividingBy: 4.0)
        let sweep = cycle < 1.9
        let prog = sweep ? (cycle / 1.9) : 0.0
        let env = sweep ? min(1.0, sin(Double.pi * prog) * 1.25) : 0.0
        let centerCol = -4.0 + prog * (Double(cols) + 8.0)

        let baseR = 158.0 / 255.0
        let baseG = 168.0 / 255.0
        let baseB = 186.0 / 255.0

        for (rIdx, rowStr) in Self.matrix.enumerated() {
            for (cIdx, ch) in rowStr.enumerated() where ch == "1" {
                var boost = 0.0
                if sweep {
                    let dist = (Double(cIdx) - centerCol) / 3.8
                    boost = env * exp(-(dist * dist))
                }
                let r = min(1.0, baseR + (1.0 - baseR) * boost)
                let g = min(1.0, baseG + (1.0 - baseG) * boost)
                let b = min(1.0, baseB + (1.0 - baseB) * boost)

                let cx = originX + (CGFloat(cIdx) + 0.5) * pitch
                let cy = originY + (CGFloat(rIdx) + 0.5) * pitch
                let rect = CGRect(x: cx - dotD * 0.5, y: cy - dotD * 0.5, width: dotD, height: dotD)

                if boost > 0.28 {
                    let halo = rect.insetBy(dx: -1.4, dy: -1.4)
                    context.fill(
                        Path(ellipseIn: halo),
                        with: .color(Color(red: 0.72, green: 0.92, blue: 1.0).opacity(boost * 0.28))
                    )
                }
                context.fill(Path(ellipseIn: rect), with: .color(Color(red: r, green: g, blue: b)))
            }
        }
    }
}
