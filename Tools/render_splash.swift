// Vẽ logo splash nền trong suốt 600×600: `swift Tools/render_splash.swift <out.png>`
import AppKit
import SwiftUI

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

struct Logo: View {
    var body: some View {
        let s: CGFloat = 600
        let green = Color(red: 0.07, green: 0.78, blue: 0.47)
        ZStack {
            ForEach(0..<2) { i in
                let d = s * (0.68 + CGFloat(i) * 0.26)
                let style = StrokeStyle(lineWidth: s * 0.045, lineCap: .round)
                Group {
                    Arc(start: 200, end: 250).stroke(green.opacity(1 - Double(i) * 0.45), style: style)
                    Arc(start: 290, end: 340).stroke(green.opacity(1 - Double(i) * 0.45), style: style)
                }
                .frame(width: d, height: d)
                .position(x: s / 2, y: s * 0.56)
            }
            NavArrowShape()
                .fill(.white)
                .frame(width: s * 0.46, height: s * 0.52)
                .position(x: s / 2, y: s * 0.58)
        }
        .frame(width: s, height: s)
    }
}

let out = CommandLine.arguments.dropFirst().first ?? "splash.png"
MainActor.assumeIsolated {
    let renderer = ImageRenderer(content: Logo())
    renderer.scale = 1
    guard let cg = renderer.cgImage else { fatalError("render failed") }
    let rep = NSBitmapImageRep(cgImage: cg)
    try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
    print("wrote \(out) \(cg.width)x\(cg.height)")
}
