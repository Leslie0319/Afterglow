import AppKit

// Draw the same horizon at every icon scale. No external icon font or artwork.
let folder = URL(fileURLWithPath: CommandLine.arguments[1], isDirectory: true)
let rgb = CGColorSpaceCreateDeviceRGB()
func tint(_ r: CGFloat, _ g: CGFloat, _ b: CGFloat, _ a: CGFloat = 1) -> CGColor {
    CGColor(red:r, green:g, blue:b, alpha:a)
}
for point in [16, 32, 128, 256, 512] {
    for scale in [1, 2] {
        let pixels = point * scale
        let ctx = CGContext(data: nil, width: pixels, height: pixels, bitsPerComponent: 8,
                            bytesPerRow: 0, space: rgb, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
        ctx.scaleBy(x: CGFloat(pixels)/1024, y: CGFloat(pixels)/1024)
        let outline = CGPath(roundedRect: CGRect(x: 101,y:101,width:822,height:822), cornerWidth: 187,
                             cornerHeight: 187, transform: nil)
        ctx.saveGState()
        ctx.setShadow(offset: CGSize(width:0,height:-10), blur: 20, color: tint(0,0,0,0.34))
        ctx.addPath(outline)
        ctx.setFillColor(tint(0.1,0.09,0.15))
        ctx.fillPath()
        ctx.restoreGState()
        ctx.addPath(outline)
        ctx.clip()
        let halo = CGGradient(colorsSpace: rgb, colors: [
            tint(1,0.83,0.45), tint(1,0.38,0.15), tint(0.50,0.21,0.30), tint(0.14,0.10,0.21),
            tint(0.07,0.06,0.12)
        ] as CFArray, locations: [0,0.26,0.52,0.82,1])!
        let center = CGPoint(x: 512, y: 450)
        ctx.drawRadialGradient(halo, startCenter: center, startRadius: 35,
                               endCenter: center, endRadius: 565, options: [.drawsAfterEndLocation, .drawsBeforeStartLocation])
        ctx.setStrokeColor(tint(1,0.78,0.62,0.35))
        ctx.setLineWidth(5)
        for r in [246.0, 318.0] {
            ctx.strokeEllipse(in: CGRect(x:512-r, y:450-r, width:r*2, height:r*2))
        }
        ctx.setFillColor(tint(1,0.94,0.76))
        ctx.fillEllipse(in:CGRect(x:325,y:297,width:374,height:374))
        ctx.setFillColor(tint(0.10,0.085,0.16))
        ctx.fill(CGRect(x:0, y:0,width:1024,height:454))
        ctx.setFillColor(tint(1,0.71,0.4))
        ctx.fill(CGRect(x:0,y:448,width:1024,height:13))
        for (i, width) in [344.0,232.0,136.0,62.0].enumerated() {
            ctx.setFillColor(tint(1,0.71-Double(i)*0.09,0.4,1-Double(i)*0.1))
            ctx.addPath(CGPath(roundedRect: CGRect(x:512-width/2,y:385-49*Double(i),width:width,height:22),
                               cornerWidth:11,cornerHeight:11,transform:nil))
            ctx.fillPath()
        }
        ctx.addPath(outline)
        ctx.setStrokeColor(tint(1,0.92,0.86,0.23))
        ctx.setLineWidth(8)
        ctx.strokePath()
        let name = "icon_\(point)x\(point)" + (scale == 1 ? "" : "@2x") + ".png"
        let rep = NSBitmapImageRep(cgImage: ctx.makeImage()!)
        try rep.representation(using: .png, properties: [:])!.write(to: folder.appendingPathComponent(name))
    }
}
