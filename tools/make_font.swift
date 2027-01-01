// Draws the letters for the screen from font files:
// swift make_font.swift TERMINAL_FONT TITLE_FONT MENU_FONT OUTPUT
//
// The first font's letters must all be equally wide. The output has, for each size in SIZES, characters 33 to 126, one after another. Each is one byte
// for each pixel of its cell, row by row: how much of that pixel the letter covers, from 0 to 255.
// Then, for the fonts of titles and menus: a byte for the width of a space and of each of those characters, and
// their pictures at the one size in LABEL. The sizes are in kernel/hardware/font.blood too.
import CoreText
import Foundation

let SIZES: [(width: Int, height: Int, small: CGFloat)] = [ // of a cell, and how tall an x is, in whole pixels so it's crisp
    (8, 16, 7), (9, 18, 8), (10, 20, 9), (11, 22, 10), (13, 26, 12), (15, 30, 14), (18, 35, 16), (20, 40, 18),
]
let LABEL = (width: 18, height: 22, small: CGFloat(8), left: 2, baseline: 6) // room at the left for letters that stick out
func load(_ path: String) -> CTFont {
    let found = CTFontManagerCreateFontDescriptorsFromURL(URL(fileURLWithPath: path) as CFURL) as! [CTFontDescriptor]
    let unit = CTFontCreateWithFontDescriptor(found[0], 1000, nil)
    print(CTFontCopyFullName(unit), "|", CTFontCopyName(unit, kCTFontLicenseNameKey) as String? ?? "", "|", CTFontCopyName(unit, kCTFontCopyrightNameKey) as String? ?? "", "|", CTFontCopyName(unit, kCTFontVersionNameKey) as String? ?? "")
    return unit
}
func glyph(_ font: CTFont, _ code: UInt16) -> CGGlyph { var c = code, g = CGGlyph(0); CTFontGetGlyphsForCharacters(font, &c, &g, 1); return g }

func draw(_ font: CTFont, _ code: UInt16, _ width: Int, _ height: Int, _ place: CGPoint, _ stretch: CGFloat) -> [UInt8] {
    var pixels = [UInt8](repeating: 0, count: width * height)
    let context = CGContext(data: &pixels, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width,
        space: CGColorSpaceCreateDeviceGray(), bitmapInfo: CGImageAlphaInfo.none.rawValue)!
    context.setShouldAntialias(true); context.setAllowsFontSmoothing(false); context.setShouldSmoothFonts(false)
    context.setAllowsFontSubpixelPositioning(true); context.setShouldSubpixelPositionFonts(true)
    context.setAllowsFontSubpixelQuantization(false); context.setShouldSubpixelQuantizeFonts(false)
    context.setFillColor(gray: 1, alpha: 1)
    context.scaleBy(x: stretch, y: 1)
    var g = glyph(font, code), at = place
    CTFontDrawGlyphs(font, &g, &at, 1, context)
    context.flush()
    return pixels
}

var all = Data()
let unit = load(CommandLine.arguments[1])
for size in SIZES {
    let points = 1000 * size.small / CTFontGetXHeight(unit)
    let font = CTFontCreateCopyWithAttributes(unit, points, nil, nil)
    var m = glyph(font, 109), advance = CGSize.zero
    CTFontGetAdvancesForGlyphs(font, .horizontal, &m, &advance, 1)
    let cap = CTFontGetCapHeight(font), low = CTFontGetDescent(font)
    let baseline = ((CGFloat(size.height) - cap - low) / 2 + low * 0.95).rounded() // whole pixels, from the bottom
    for code in UInt16(33)...126 { // so that letters fit their cells exactly
        all.append(contentsOf: draw(font, code, size.width, size.height, CGPoint(x: 0, y: baseline), CGFloat(size.width) / advance.width))
    }
    print(size.width, size.height, "points", points, "advance", advance.width, "cap", cap, "baseline", baseline)
}
for path in CommandLine.arguments[2...3] {
    let unit = load(path)
    let font = CTFontCreateCopyWithAttributes(unit, 1000 * LABEL.small / CTFontGetXHeight(unit), nil, nil)
    for code in UInt16(32)...126 {
        var g = glyph(font, code), advance = CGSize.zero
        CTFontGetAdvancesForGlyphs(font, .horizontal, &g, &advance, 1)
        all.append(UInt8(advance.width.rounded()))
    }
    for code in UInt16(33)...126 {
        all.append(contentsOf: draw(font, code, LABEL.width, LABEL.height, CGPoint(x: LABEL.left, y: LABEL.baseline), 1))
    }
}
try! all.write(to: URL(fileURLWithPath: CommandLine.arguments[4]))
print(all.count, "bytes")
