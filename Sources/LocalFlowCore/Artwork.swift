import AppKit

/// A speech bubble holding a sound wave that ends in a text cursor. Shared by the app icon and the menu bar.
public enum Artwork {
    /// Shapes in a unit square, origin bottom left.
    static func bubble() -> NSBezierPath {
        let body = NSRect(x: 0.04, y: 0.23, width: 0.92, height: 0.69), r = 0.2
        let p = NSBezierPath()
        p.move(to: NSPoint(x: body.minX + r, y: body.maxY))
        p.appendArc(from: NSPoint(x: body.maxX, y: body.maxY), to: NSPoint(x: body.maxX, y: body.minY), radius: r)
        p.appendArc(from: NSPoint(x: body.maxX, y: body.minY), to: NSPoint(x: body.minX, y: body.minY), radius: r)
        p.line(to: NSPoint(x: 0.46, y: body.minY))
        p.line(to: NSPoint(x: 0.25, y: 0.06))
        p.line(to: NSPoint(x: 0.25, y: body.minY))
        p.appendArc(from: NSPoint(x: body.minX, y: body.minY), to: NSPoint(x: body.minX, y: body.maxY), radius: r)
        p.appendArc(from: NSPoint(x: body.minX, y: body.maxY), to: NSPoint(x: body.maxX, y: body.maxY), radius: r)
        p.close()
        p.lineJoinStyle = .round
        return p
    }
    static func wave() -> NSBezierPath {
        let p = NSBezierPath()
        for (x, h) in [(0.21, 0.13), (0.34, 0.34), (0.47, 0.2)] {
            p.move(to: NSPoint(x: x, y: 0.575 - h / 2)); p.line(to: NSPoint(x: x, y: 0.575 + h / 2))
        }
        p.lineCapStyle = .round
        return p
    }
    static func cursor() -> NSBezierPath {
        let p = NSBezierPath(), x = 0.71, top = 0.775, bottom = 0.375, w = 0.085
        p.move(to: NSPoint(x: x, y: bottom)); p.line(to: NSPoint(x: x, y: top))
        for y in [bottom, top] { p.move(to: NSPoint(x: x - w, y: y)); p.line(to: NSPoint(x: x + w, y: y)) }
        p.lineCapStyle = .round
        return p
    }
    static func place(_ path: NSBezierPath, in r: NSRect, width: CGFloat) -> NSBezierPath {
        let t = AffineTransform(translationByX: r.minX, byY: r.minY), q = path.copy() as! NSBezierPath
        q.transform(using: AffineTransform(scaleByX: r.width, byY: r.height)); q.transform(using: t)
        q.lineWidth = width * r.width
        return q
    }

    /// Outline when idle, solid while listening. Template, so macOS colors it for light and dark menu bars.
    public static func menuBar(listening: Bool) -> NSImage {
        let image = NSImage(size: NSSize(width: 20, height: 18), flipped: false) { _ in
            let r = NSRect(x: 1, y: 0, width: 18, height: 18)
            NSColor.black.set()
            let b = place(bubble(), in: r, width: 0.08)
            b.stroke()
            if listening { b.fill(); NSGraphicsContext.current?.compositingOperation = .destinationOut }
            place(wave(), in: r, width: 0.085).stroke()
            place(cursor(), in: r, width: 0.075).stroke()
            return true
        }
        image.isTemplate = true
        return image
    }

    public static func appIcon(pixels: Int) -> NSBitmapImageRep {
        let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: pixels, pixelsHigh: pixels, bitsPerSample: 8, samplesPerPixel: 4,
                                   hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
        NSGraphicsContext.saveGraphicsState()
        defer { NSGraphicsContext.restoreGraphicsState() }
        NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
        let s = CGFloat(pixels) / 1024
        func color(_ hex: Int) -> NSColor {
            NSColor(srgbRed: CGFloat(hex >> 16) / 255, green: CGFloat(hex >> 8 & 255) / 255, blue: CGFloat(hex & 255) / 255, alpha: 1)
        }
        let tile = NSBezierPath(roundedRect: NSRect(x: 100 * s, y: 100 * s, width: 824 * s, height: 824 * s), xRadius: 186 * s, yRadius: 186 * s)
        // Near-black, lit softly from above, with a thin bright rim along the top edge.
        NSGradient(starting: color(0x0A0A0C), ending: color(0x26262B))!.draw(in: tile, angle: 90)
        NSGraphicsContext.saveGraphicsState()
        tile.addClip()
        let light = NSPoint(x: 512 * s, y: 960 * s)
        NSGradient(starting: NSColor(white: 1, alpha: 0.24), ending: NSColor(white: 1, alpha: 0))!
            .draw(fromCenter: light, radius: 0, toCenter: light, radius: 620 * s, options: [])
        NSGraphicsContext.restoreGraphicsState()
        let inner = NSBezierPath(roundedRect: NSRect(x: 103 * s, y: 103 * s, width: 818 * s, height: 818 * s), xRadius: 183 * s, yRadius: 183 * s)
        inner.append(NSBezierPath(roundedRect: NSRect(x: 109 * s, y: 109 * s, width: 806 * s, height: 806 * s), xRadius: 177 * s, yRadius: 177 * s))
        inner.windingRule = .evenOdd
        NSGradient(starting: NSColor(white: 1, alpha: 0.05), ending: NSColor(white: 1, alpha: 0.45))!.draw(in: inner, angle: 90)

        let r = NSRect(x: 222 * s, y: 205 * s, width: 580 * s, height: 580 * s)
        NSGraphicsContext.saveGraphicsState()
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(white: 0, alpha: 0.6); shadow.shadowBlurRadius = 40 * s; shadow.shadowOffset = NSSize(width: 0, height: -14 * s)
        shadow.set()
        color(0xFFFFFF).setFill()
        place(bubble(), in: r, width: 0).fill()
        NSGraphicsContext.restoreGraphicsState()
        NSGradient(starting: color(0xCFCFD6), ending: color(0xFFFFFF))!.draw(in: place(bubble(), in: r, width: 0), angle: 90)
        color(0x111114).setStroke()
        place(wave(), in: r, width: 0.08).stroke()
        place(cursor(), in: r, width: 0.065).stroke()
        return rep
    }
}
