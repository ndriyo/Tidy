#!/usr/bin/env bash
# Generate a placeholder Scripts/AppIcon.icns using only built-in macOS tools.
set -euo pipefail
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
WORK="$(mktemp -d)"
trap 'rm -rf "$WORK"' EXIT
SET="$WORK/AppIcon.iconset"
mkdir -p "$SET"

cat > "$WORK/draw.swift" <<'SWIFT'
import AppKit
let out = CommandLine.arguments[1]
let size = 1024
guard let rep = NSBitmapImageRep(bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size,
    bitsPerSample: 8, samplesPerPixel: 4, hasAlpha: true, isPlanar: false,
    colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0) else { exit(1) }
NSGraphicsContext.saveGraphicsState()
NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: rep)
let rect = NSRect(x: 0, y: 0, width: size, height: size)
let bg = NSBezierPath(roundedRect: rect.insetBy(dx: 40, dy: 40), xRadius: 200, yRadius: 200)
NSGradient(starting: NSColor(calibratedRed: 0.20, green: 0.78, blue: 0.62, alpha: 1),
           ending: NSColor(calibratedRed: 0.10, green: 0.45, blue: 0.75, alpha: 1))!.draw(in: bg, angle: -90)
// Sparkle: a four-point star
let c = NSPoint(x: 512, y: 512)
let star = NSBezierPath()
let r1: CGFloat = 300, r2: CGFloat = 60
for i in 0..<8 {
    let a = CGFloat(i) * .pi / 4 + .pi / 2
    let r = i % 2 == 0 ? r1 : r2
    let p = NSPoint(x: c.x + r * cos(a), y: c.y + r * sin(a))
    i == 0 ? star.move(to: p) : star.line(to: p)
}
star.close()
NSColor.white.setFill(); star.fill()
NSGraphicsContext.restoreGraphicsState()
try! rep.representation(using: .png, properties: [:])!.write(to: URL(fileURLWithPath: out))
SWIFT

swift "$WORK/draw.swift" "$WORK/icon_1024.png"
for s in 16 32 128 256 512; do
  sips -z $s $s "$WORK/icon_1024.png" --out "$SET/icon_${s}x${s}.png" >/dev/null
  d=$((s*2))
  sips -z $d $d "$WORK/icon_1024.png" --out "$SET/icon_${s}x${s}@2x.png" >/dev/null
done
iconutil -c icns "$SET" -o "$HERE/AppIcon.icns"
echo "Wrote $HERE/AppIcon.icns"
