import Foundation
import UIKit

/// Procedural per-family slide renderer. Original generative artwork:
/// motifs are drawn with CoreGraphics per style family (numbers/news/
/// map/characters/blocks/ink/print/screen/graph/deco/watercolor/
/// pictogram/textbook) — no copied assets or third-party engines.
enum StyleRenderer {

    static func render(scene: Scene, index: Int, total: Int, style: VideoStyle, size: (Int, Int)) -> UIImage {
        let rect = CGRect(x: 0, y: 0, width: size.0, height: size.1)
        let (r, g, b) = style.themeRGB
        let light = (style.family == .ink || style.family == .watercolor || style.family == .textbook)
        let ink = light ? UIColor(red: 0.16, green: 0.14, blue: 0.12, alpha: 1)
                        : UIColor.white
        return UIGraphicsImageRenderer(size: rect.size).image { ctx in
            let c = ctx.cgContext
            // base + vertical gradient feel (two bands)
            UIColor(red: r, green: g, blue: b, alpha: 1).setFill(); ctx.fill(rect)
            ink.withAlphaComponent(light ? 0.10 : 0.13).setFill()
            ctx.fill(CGRect(x: 0, y: rect.height * 0.60, width: rect.width, height: rect.height * 0.40))

            motif(c, rect, style: style, index: index, total: total, scene: scene, ink: ink, light: light)

            // scene index
            ("\(index + 1)/\(total)" as NSString).draw(
                at: CGPoint(x: rect.width * 0.045, y: rect.height * 0.045),
                withAttributes: [.font: UIFont.systemFont(ofSize: rect.height * 0.032, weight: .bold),
                                 .foregroundColor: ink.withAlphaComponent(0.75)])
            // caption
            let para = NSMutableParagraphStyle()
            para.alignment = .center; para.lineSpacing = rect.height * 0.006
            (scene.caption as NSString).draw(
                in: CGRect(x: rect.width * 0.09, y: rect.height * 0.66, width: rect.width * 0.82, height: rect.height * 0.24),
                withAttributes: [.font: UIFont.systemFont(ofSize: rect.height * 0.042, weight: .semibold),
                                 .foregroundColor: ink, .paragraphStyle: para])
            // style label
            (style.rawValue.uppercased() as NSString).draw(
                at: CGPoint(x: rect.width * 0.045, y: rect.height * 0.94),
                withAttributes: [.font: UIFont.systemFont(ofSize: rect.height * 0.020, weight: .bold),
                                 .foregroundColor: ink.withAlphaComponent(0.65)])
        }
    }

    private static func hash01(_ n: Int) -> Double {
        let x = sin(Double(n) * 127.1 + 311.7) * 43758.5453
        return x - floor(x)
    }

    private static func motif(_ c: CGContext, _ rect: CGRect, style: VideoStyle, index: Int, total: Int, scene: Scene, ink: UIColor, light: Bool) {
        let W = rect.width, H = rect.height
        switch style.family {
        case .numbers:
            // giant counter + gauge arc
            let num = "\(index + 1)00"
            (num as NSString).draw(
                in: CGRect(x: W * 0.08, y: H * 0.12, width: W * 0.84, height: H * 0.34),
                withAttributes: [.font: UIFont.systemFont(ofSize: H * 0.30, weight: .black),
                                 .foregroundColor: UIColor(red: 0.35, green: 0.95, blue: 0.55, alpha: 0.9),
                                 .paragraphStyle: centered])
            c.setStrokeColor(UIColor(red: 0.35, green: 0.95, blue: 0.55, alpha: 0.8).cgColor)
            c.setLineWidth(H * 0.012)
            c.addArc(center: CGPoint(x: W * 0.5, y: H * 0.40), radius: W * 0.20,
                     startAngle: .pi * 0.85, endAngle: .pi * (0.85 + 1.3 * fracText(index: index, total: total)), clockwise: false)
            c.strokePath()
        case .news:
            // evidence card + lower third
            UIColor.white.withAlphaComponent(0.92).setFill()
            roundRect(c, CGRect(x: W * 0.58, y: H * 0.10, width: W * 0.36, height: H * 0.30), radius: 12)
            UIColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1).setFill()
            ctxFillRect(CGRect(x: W * 0.58, y: H * 0.10, width: W * 0.36, height: H * 0.07))
            for i in 0..<4 {
                UIColor.black.withAlphaComponent(0.35).setFill()
                ctxFillRect(CGRect(x: W * 0.62, y: H * (0.21 + Double(i) * 0.045), width: W * (0.28 - Double(i) * 0.03), height: H * 0.018))
            }
            UIColor(red: 0.75, green: 0.12, blue: 0.12, alpha: 1).setFill()
            ctxFillRect(CGRect(x: 0, y: H * 0.56, width: W, height: H * 0.075))
            ("NEWS REBUILD" as NSString).draw(at: CGPoint(x: W * 0.045, y: H * 0.578),
                withAttributes: [.font: UIFont.systemFont(ofSize: H * 0.034, weight: .heavy), .foregroundColor: UIColor.white])
            drawHeads(c, rect, count: 2 + index % 3, baseY: H * 0.56, ink: ink, light: light)
        case .map:
            // contour rings + route
            c.setStrokeColor(UIColor(red: 0.55, green: 0.85, blue: 0.75, alpha: style == .warMaps ? 0.5 : 0.75).cgColor)
            for k in 1...6 {
                let rad = W * 0.045 * Double(k)
                c.addEllipse(in: CGRect(x: W * 0.30 - rad, y: H * 0.30 - rad * 0.62, width: rad * 2, height: rad * 1.24))
                c.setLineWidth(1.6); c.strokePath()
            }
            UIColor(red: 0.92, green: 0.55, blue: 0.20, alpha: 0.95).setFill()
            let path = UIBezierPath()
            path.move(to: CGPoint(x: W * 0.12, y: H * 0.48))
            for i in 1...6 {
                let x = W * (0.12 + 0.13 * Double(i)); let y = H * (0.48 - 0.05 * Double(i) + 0.03 * sin(Double(i) * 1.7 + Double(index)))
                path.addLine(to: CGPoint(x: x, y: y))
                UIBezierPath(ovalIn: CGRect(x: x - 7, y: y - 7, width: 14, height: 14)).fill()
            }
            path.setStrokeColor(UIColor(red: 0.92, green: 0.55, blue: 0.20, alpha: 0.9)); path.lineWidth = 4; path.stroke()
        case .characters:
            drawHeads(c, rect, count: 2 + index % 3, baseY: H * 0.62, ink: ink, light: light)
            if style == .showdown || style == .stickmanCinema {
                // impact burst
                UIColor(red: 0.95, green: 0.75, blue: 0.20, alpha: 0.9).setFill()
                for k in 0..<8 {
                    let a = Double(k) * .pi / 4 + Double(index) * 0.3
                    let p = UIBezierPath()
                    p.move(to: CGPoint(x: W * 0.5, y: H * 0.36))
                    p.addLine(to: CGPoint(x: W * 0.5 + cos(a) * W * 0.16, y: H * 0.36 + sin(a) * W * 0.16))
                    p.addLine(to: CGPoint(x: W * 0.5 + cos(a + 0.25) * W * 0.07, y: H * 0.36 + sin(a + 0.25) * W * 0.07))
                    p.close(); p.fill()
                }
            }
        case .blocks:
            let cell = W / 28
            for gx in 0..<28 {
                for gy in 0..<16 {
                    let v = hash01(index * 7919 + gx * 31 + gy * 17)
                    if v < 0.42 { continue }
                    let shade = v < 0.62 ? UIColor(red: 0.30, green: 0.62, blue: 0.24, alpha: 0.85)
                                : v < 0.82 ? UIColor(red: 0.55, green: 0.42, blue: 0.26, alpha: 0.85)
                                           : UIColor(red: 0.45, green: 0.45, blue: 0.48, alpha: 0.85)
                    shade.setFill()
                    ctxFillRect(CGRect(x: CGFloat(gx) * cell, y: CGFloat(gy) * cell * 0.9, width: cell - 2, height: cell - 2))
                }
            }
        case .ink:
            // brush strokes
            for s in 0..<4 {
                let p = UIBezierPath()
                let y0 = H * (0.16 + 0.09 * Double(s)) + H * 0.02 * sin(Double(index + s))
                p.move(to: CGPoint(x: W * 0.10, y: y0))
                p.addCurve(to: CGPoint(x: W * (0.55 + 0.08 * Double(s)), y: y0 + H * 0.03),
                           controlPoint1: CGPoint(x: W * 0.30, y: y0 - H * 0.05),
                           controlPoint2: CGPoint(x: W * 0.42, y: y0 + H * 0.06))
                p.setStrokeColor(UIColor.black.withAlphaComponent(0.75 - 0.12 * Double(s)))
                p.lineWidth = H * (0.016 - 0.002 * Double(s)); p.lineCapStyle = .round; p.stroke()
            }
            // red seal
            UIColor(red: 0.72, green: 0.16, blue: 0.12, alpha: 0.95).setFill()
            roundRect(c, CGRect(x: W * 0.80, y: H * 0.40, width: H * 0.085, height: H * 0.085), radius: 6)
            ("FR" as NSString).draw(in: CGRect(x: W * 0.80, y: H * 0.425, width: H * 0.085, height: H * 0.05),
                withAttributes: [.font: UIFont.systemFont(ofSize: H * 0.034, weight: .black),
                                 .foregroundColor: UIColor.white, .paragraphStyle: centered])
        case .print:
            c.setStrokeColor(UIColor.white.withAlphaComponent(0.35).cgColor); c.setLineWidth(1.4)
            for k in 0..<26 {
                let y = H * 0.08 + H * 0.02 * Double(k)
                c.move(to: CGPoint(x: 0, y: y)); c.addLine(to: CGPoint(x: W * (0.25 + 0.7 * hash01(k * 3 + index)), y: y - H * 0.05)); c.strokePath()
            }
            UIColor(red: 0.82, green: 0.16, blue: 0.12, alpha: 0.95).setFill()
            c.addEllipse(in: CGRect(x: W * 0.66, y: H * 0.14, width: H * 0.20, height: H * 0.20)); c.fillPath()
        case .screen:
            // scanlines + glitch bars + frame
            UIColor.white.withAlphaComponent(0.85).setStrokeColor()
            c.setLineWidth(3); c.stroke(CGRect(x: W * 0.03, y: H * 0.03, width: W * 0.94, height: H * 0.60))
            for k in 0..<14 {
                UIColor.white.withAlphaComponent(0.06).setFill()
                ctxFillRect(CGRect(x: 0, y: H * (0.05 + 0.04 * Double(k)), width: W, height: H * 0.012))
            }
            for k in 0..<3 {
                UIColor(red: 0.30, green: 0.85, blue: 0.95, alpha: 0.35).setFill()
                let y = H * (0.18 + 0.14 * Double(k) + 0.03 * sin(Double(index + k)))
                ctxFillRect(CGRect(x: W * 0.03, y: y, width: W * (0.3 + 0.25 * hash01(index * 13 + k)), height: H * 0.03))
            }
        case .graph:
            c.setStrokeColor(UIColor.white.withAlphaComponent(0.14).cgColor); c.setLineWidth(1)
            let step = W / 18
            for i in 0...18 {
                c.move(to: CGPoint(x: CGFloat(i) * step, y: 0)); c.addLine(to: CGPoint(x: CGFloat(i) * step, y: H * 0.62)); c.strokePath()
                c.move(to: CGPoint(x: 0, y: CGFloat(i) * step * 0.62)); c.addLine(to: CGPoint(x: W, y: CGFloat(i) * step * 0.62)); c.strokePath()
            }
            let p = UIBezierPath(); p.move(to: CGPoint(x: W * 0.06, y: H * 0.55))
            for i in 1...7 {
                p.addLine(to: CGPoint(x: W * (0.06 + 0.13 * Double(i)),
                                      y: H * (0.55 - 0.06 * Double(i) + 0.025 * sin(Double(i * 2 + index)))))
            }
            p.setStrokeColor(UIColor(red: 0.35, green: 0.90, blue: 0.95, alpha: 0.95)); p.lineWidth = 5; p.stroke()
        case .deco:
            let gold = UIColor(red: 0.85, green: 0.65, blue: 0.25, alpha: 0.9)
            for k in 0..<13 {
                let a = .pi + Double(k) * .pi / 12
                let p = UIBezierPath()
                p.move(to: CGPoint(x: W * 0.5, y: H * 0.62))
                p.addLine(to: CGPoint(x: W * 0.5 + cos(a) * W * 0.55, y: H * 0.62 + sin(a) * W * 0.55))
                p.lineWidth = 3; p.setStrokeColor(gold.withAlphaComponent(0.55)); p.stroke()
            }
            let initial = String(scene.caption.prefix(1)).uppercased()
            (initial as NSString).draw(in: CGRect(x: W * 0.30, y: H * 0.10, width: W * 0.40, height: H * 0.30),
                withAttributes: [.font: UIFont.systemFont(ofSize: H * 0.26, weight: .black),
                                 .foregroundColor: gold, .paragraphStyle: centered])
        case .watercolor:
            for k in 0..<7 {
                let x = W * (0.10 + 0.75 * hash01(index * 29 + k * 7)); let y = H * (0.10 + 0.42 * hash01(index * 41 + k * 11))
                let rad = H * (0.05 + 0.09 * hash01(k * 3 + index))
                let col = k == 3 ? UIColor(red: 0.78, green: 0.22, blue: 0.14, alpha: 0.45)
                                 : UIColor(red: 0.35 + 0.3 * hash01(k + index), green: 0.45, blue: 0.55, alpha: 0.30)
                col.setFill()
                c.addEllipse(in: CGRect(x: x - rad, y: y - rad * 0.7, width: rad * 2, height: rad * 1.4)); c.fillPath()
            }
        case .pictogram:
            for k in 0..<5 {
                let cx = W * (0.16 + 0.17 * Double(k)); let cy = H * 0.34
                c.setStrokeColor(ink.withAlphaComponent(0.85).cgColor); c.setLineWidth(4)
                c.addEllipse(in: CGRect(x: cx - W * 0.045, y: cy - W * 0.045, width: W * 0.09, height: W * 0.09)); c.strokePath()
                ink.withAlphaComponent(0.9).setFill()
                switch (k + index) % 3 {
                case 0: c.addEllipse(in: CGRect(x: cx - 10, y: cy - 10, width: 20, height: 20)); c.fillPath()
                case 1:
                    c.move(to: CGPoint(x: cx, y: cy - 16)); c.addLine(to: CGPoint(x: cx + 15, y: cy + 12)); c.addLine(to: CGPoint(x: cx - 15, y: cy + 12)); c.closePath(); c.fillPath()
                default:
                    c.addRect(CGRect(x: cx - 12, y: cy - 12, width: 24, height: 24)); c.fillPath()
                }
            }
        case .textbook:
            UIColor.white.withAlphaComponent(0.92).setFill()
            ctxFillRect(CGRect(x: W * 0.06, y: H * 0.08, width: W * 0.88, height: H * 0.52))
            UIColor(red: 0.78, green: 0.20, blue: 0.16, alpha: 0.8).setFill()
            ctxFillRect(CGRect(x: W * 0.12, y: H * 0.08, width: 3, height: H * 0.52))
            for k in 0..<6 {
                UIColor.black.withAlphaComponent(0.30).setFill()
                ctxFillRect(CGRect(x: W * 0.16, y: H * (0.16 + 0.07 * Double(k)), width: W * (0.45 + 0.3 * hash01(k * 7 + index)), height: H * 0.016))
            }
            UIColor(red: 0.20, green: 0.35, blue: 0.60, alpha: 0.95).setFill()
            roundRect(c, CGRect(x: W * 0.62, y: H * 0.12, width: W * 0.26, height: H * 0.07), radius: 8)
        }
    }

    private static var centered: NSParagraphStyle {
        let p = NSMutableParagraphStyle(); p.alignment = .center; return p
    }
    private static func fracText(index: Int, total: Int) -> Double { total > 1 ? Double(index + 1) / Double(total) : 0.5 }
    private static func ctxFillRect(_ r: CGRect) { UIRectFill(r) }
    private static func roundRect(_ c: CGContext, _ r: CGRect, radius: CGFloat) {
        let p = UIBezierPath(roundedRect: r, cornerRadius: radius); p.fill()
    }
    private static func drawHeads(_ c: CGContext, _ rect: CGRect, count: Int, baseY: CGFloat, ink: UIColor, light: Bool) {
        let W = rect.width, H = rect.height
        for i in 0..<count {
            let cx = W * (0.22 + 0.56 * (count == 1 ? 0.5 : Double(i) / Double(max(1, count - 1))))
            let hr = H * 0.055
            let bodyH = H * (0.10 + 0.03 * hash01(i * 5 + Int(baseY)))
            ink.withAlphaComponent(light ? 0.85 : 0.92).setFill()
            c.addEllipse(in: CGRect(x: cx - hr, y: baseY - hr * 2 - bodyH, width: hr * 2, height: hr * 2)); c.fillPath()
            roundRect(c, CGRect(x: cx - hr * 1.15, y: baseY - bodyH, width: hr * 2.3, height: bodyH), radius: hr * 0.5)
        }
    }
}
