// Draws the letters for the screen from a font file: swift make_font.swift FONT OUTPUT
//
// The output has, for each size in SIZES, characters 33 to 126, one after another. Each is one byte
// for each pixel of its cell, row by row: how much of that pixel the letter covers, from 0 to 255.
// The sizes are in kernel/hardware/font.blood too.
import CoreText
import Foundation

let SIZES: [(width: Int, height: Int, small: CGFloat)] = [ // of a cell, and how tall an x is, in whole pixels so it's crisp
    (8, 16, 7), (9, 18, 8), (10, 20, 9), (11, 22, 10), (13, 26, 12), (15, 30, 14), (18, 35, 16), (20, 40, 18),
]
let file = URL(fileURLWithPath: CommandLine.arguments[1])
let found = CTFontManagerCreateFontDescriptorsFromURL(file as CFURL) as! [CTFontDescriptor]
let unit = CTFontCreateWithFontDescriptor(found[0], 1000, nil)
print(CTFontCopyFullName(unit), "|", CTFontCopyName(unit, kCTFontLicenseNameKey) as String? ?? "", "|", CTFontCopyName(unit, kCTFontCopyrightNameKey) as String? ?? "", "|", CTFontCopyName(unit, kCTFontVersionNameKey) as String? ?? "")
func glyph(_ font: CTFont, _ code: UInt16) -> CGGlyph { var c = code, g = CGGlyph(0); CTFontGetGlyphsForCharacters(font, &c, &g, 1); return g }

var all = Data()
for size in SIZES {
    let points = 1000 * size.small / CTFontGetXHeight(unit)
    let font = CTFontCreateCopyWithAttributes(unit, points, nil, nil)
    var m = glyph(font, 109), advance = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &m, &advance, 1)
    let cap = CTFontGetCapHeight(font), low = CTFontGetDescent(font)
    let baseline = ((CGFloat(size.height) - cap - low) / 2 + low * 0.95).rounded() // whole pixels, from the bottom
    for code in UInt16(33)...126 {
        var pixels = [UInt8](repeating: 0, count: size.width * size.height)
        let context = CGContext(data: &pixels, width: size.width, height: size.height, bitsPerComponent: 8, bytesPerRow: size.width,
            space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
        context.setShouldAntialias(true); context.setAllowsFontSmoothing(false); context.setShouldSmoothFonts(false)
        context.setAllowsFontSubpixelPositioning(true); context.setShouldSubpixelPositionFonts(true)
        context.setAllowsFontSubpixelQuantization(false); context.setShouldSubpixelQuantizeFonts(false)
        context.setFillColor(gray: 1, alpha: 1)
        context.scaleBy(x: CGFloat(size.width) / advance.width, y: 1) // so that letters fit their cells exactly
        var g = glyph(font, code), at = CGPoint(x: 0, y: baseline)
        CTFontDrawGlyphs(font, &g, &at, 1, context)
        context.flush()
        all.append(contentsOf: pixels)
    }
    print(size.width, size.height, "points", points, "advance", advance.width, "cap", cap, "baseline", baseline)
}
try! all.write(to: URL(fileURLWithPath: CommandLine.arguments[2]))
print(all.count, "bytes")
