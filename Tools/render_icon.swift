// Vẽ app icon MotoNav 1024×1024: `swift Tools/render_icon.swift <out.png>`
import AppKit
import SwiftUI

struct Road: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.width * 0.22, y: r.height * 1.06))
        p.addCurve(to: CGPoint(x: r.width * 0.50, y: r.height * 0.46),
                   control1: CGPoint(x: r.width * 1.02, y: r.height * 0.86),
                   control2: CGPoint(x: r.width * 0.50, y: r.height * 0.64))
        return p
    }
}

struct NavArrowShape: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.midX, y: r.minY))
        p.addLine(to: CGPoint(x: r.maxX, y: r.maxY))
        p.addLine(to: CGPoint(x: r.midX, y: r.maxY - r.height * 0.26))
        p.addLine(to: CGPoint(x: r.minX, y: r.maxY))
        p.closeSubpath()
        return p
    }
}

struct Arc: Shape {
    let start: Double, end: Double
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.addArc(center: CGPoint(x: r.midX, y: r.midY), radius: r.width / 2, startAngle: .degrees(start), endAngle: .degrees(end), clockwise: false)
        return p
    }
}

struct Icon: View {
    var body: some View {
        let s: CGFloat = 1024
        ZStack {
            LinearGradient(colors: [Color(red: 0.07, green: 0.78, blue: 0.47), Color(red: 0.03, green: 0.33, blue: 0.45), Color(red: 0.04, green: 0.12, blue: 0.27)],
                           startPoint: .topLeading, endPoint: .bottomTrailing)
            RadialGradient(colors: [.white.opacity(0.22), .clear], center: UnitPoint(x: 0.5, y: 0.30), startRadius: 0, endRadius: s * 0.45)

            // Mặt đường + viền + vạch giữa
            Road().stroke(Color.black.opacity(0.25), style: StrokeStyle(lineWidth: s * 0.20, lineCap: .round)).offset(y: s * 0.012).blur(radius: 6)
            Road().stroke(Color(white: 0.16), style: StrokeStyle(lineWidth: s * 0.18, lineCap: .round))
            Road().stroke(Color(white: 0.26), style: StrokeStyle(lineWidth: s * 0.155, lineCap: .round))
            Road().stroke(Color(red: 1.0, green: 0.82, blue: 0.25), style: StrokeStyle(lineWidth: s * 0.016, lineCap: .round, dash: [s * 0.045, s * 0.04]))

            // Sóng rung hai bên mũi tên
            ForEach(0..<2) { i in
                let d = s * (0.40 + CGFloat(i) * 0.13)
                Group {
                    Arc(start: 200, end: 250).stroke(.white.opacity(0.85 - Double(i) * 0.35), style: StrokeStyle(lineWidth: s * 0.028, lineCap: .round))
                    Arc(start: 290, end: 340).stroke(.white.opacity(0.85 - Double(i) * 0.35), style: StrokeStyle(lineWidth: s * 0.028, lineCap: .round))
                }
                .frame(width: d, height: d)
                .position(x: s / 2, y: s * 0.36)
            }

            // Mũi tên điều hướng
            NavArrowShape()
                .fill(Color.black.opacity(0.30))
                .frame(width: s * 0.30, height: s * 0.34)
                .position(x: s / 2, y: s * 0.32 + 14)
                .blur(radius: 10)
            NavArrowShape()
                .fill(LinearGradient(colors: [.white, Color(white: 0.90)], startPoint: .top, endPoint: .bottom))
                .frame(width: s * 0.30, height: s * 0.34)
                .position(x: s / 2, y: s * 0.32)
        }
        .frame(width: s, height: s)
    }
}

let out = CommandLine.arguments.dropFirst().first ?? "icon.png"
MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Icon())
    renderer.scale = 1
    renderer.isOpaque = true
    guard let cg = renderer.cgImage else { fatalError("render failed") }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
    print("wrote \(out) \(cg.width)x\(cg.height)")
}
