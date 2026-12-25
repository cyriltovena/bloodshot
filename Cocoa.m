#import <AppKit/AppKit.h>

// Keep AppKit's named font weights, string attributes and paragraph styles
// on the Cocoa side. The caller uses these values in one draw or layout pass.
static NSDictionary *attributes(NSFont *font, NSColor *color) {
    return @{NSFontAttributeName: font, NSForegroundColorAttributeName: color};
}

NSFont *BSMediumFont(CGFloat size) {
    return [NSFont systemFontOfSize:size weight:NSFontWeightMedium];
}

NSFont *BSSemiboldFont(CGFloat size) {
    return [NSFont systemFontOfSize:size weight:NSFontWeightSemibold];
}

NSDictionary *BSRegular(CGFloat size, NSColor *color) {
    return attributes([NSFont systemFontOfSize:size], color);
}

NSDictionary *BSMono(CGFloat size, NSColor *color) {
    return attributes([NSFont monospacedSystemFontOfSize:size weight:NSFontWeightMedium], color);
}

NSDictionary *BSMedium(CGFloat size, NSColor *color) {
    return attributes(BSMediumFont(size), color);
}

NSDictionary *BSSemibold(CGFloat size, NSColor *color) {
    return attributes(BSSemiboldFont(size), color);
}

NSDictionary *BSParagraph(CGFloat size, NSTextAlignment alignment) {
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.alignment = alignment;
    return @{NSFontAttributeName: BSMediumFont(size),
             NSParagraphStyleAttributeName: paragraph,
             NSForegroundColorAttributeName: NSColor.whiteColor};
}

NSSize BSNoteSize(NSString *text, CGFloat size, CGFloat width) {
    if ([text hasSuffix:@"\n"])
        text = [text stringByAppendingString:@" "];
    return [text boundingRectWithSize:NSMakeSize(width, CGFLOAT_MAX)
                              options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                           attributes:@{NSFontAttributeName: BSMediumFont(size)}].size;
}

NSString *BSString(const uint8_t *bytes, size_t length) {
    return [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
}

// Preserve the six significant digits used for fractional gap targets.
int BSDecimal(double value, uint8_t *out, size_t size) {
    return snprintf((char *)out, size, "%g", value);
}

// ARC creates these objects and AppKit retains them when they join the panel.
NSSwitch *BSSwitch(void) { return [NSSwitch new]; }
NSPopUpButton *BSPopup(void) { return [[NSPopUpButton alloc] initWithFrame:NSZeroRect pullsDown:NO]; }

NSBox *BSSeparator(void) {
    NSBox *divider = [NSBox new];
    divider.boxType = NSBoxSeparator;
    return divider;
}

void BSHeading(NSTextField *label) {
    if (@available(macOS 26.0, *))
        label.accessibilityRole = NSAccessibilityHeadingRole;
}

NSImageSymbolConfiguration *BSSymbolSize(CGFloat size, BOOL semibold) {
    return [NSImageSymbolConfiguration configurationWithPointSize:size
                                                          weight:semibold ? NSFontWeightSemibold : NSFontWeightMedium];
}

NSImage *BSToolSymbol(NSImage *glyph) {
    // SF Symbols have different optical widths. Give every label the same starting position.
    NSImage *icon = [NSImage imageWithSize:NSMakeSize(24, 18)
                                   flipped:NO
                            drawingHandler:^BOOL(NSRect rect) {
                                NSSize size = glyph.size;
                                CGFloat factor = 16 / MAX(size.width, size.height);
                                CGFloat w = round(size.width * factor), h = round(size.height * factor);
                                [glyph drawInRect:NSMakeRect(round(9 - w / 2), round(NSMidY(rect) - h / 2), w, h)];
                                return YES;
                            }];
    icon.template = YES;
    return icon;
}

// Both image and text copies stay on this Mac.
NSPasteboardType BSPreparePasteboard(NSPasteboard *board, BOOL png) {
    [board prepareForNewContentsWithOptions:NSPasteboardContentsCurrentHostOnly];
    return png ? NSPasteboardTypePNG : NSPasteboardTypeString;
}

NSAppearance *BSDarkAppearance(void) {
    return [NSAppearance appearanceNamed:NSAppearanceNameDarkAqua];
}

NSTextField *BSWordmark(NSFont *font, CGFloat spacing, NSColor *text, NSColor *accent) {
    NSMutableAttributedString *title = [[NSMutableAttributedString alloc]
        initWithString:@"Bloodshot"
            attributes:@{NSFontAttributeName: font, NSForegroundColorAttributeName: text,
                         NSKernAttributeName: @(spacing)}];
    [title addAttribute:NSForegroundColorAttributeName value:accent range:[title.string rangeOfString:@"Blood"]];
    return [NSTextField labelWithAttributedString:title];
}

NSBitmapImageRep *BSBitmap(NSInteger w, NSInteger h) {
    return [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                 pixelsWide:w
                                                 pixelsHigh:h
                                              bitsPerSample:8
                                            samplesPerPixel:4
                                                   hasAlpha:YES
                                                   isPlanar:NO
                                             colorSpaceName:NSDeviceRGBColorSpace
                                                bytesPerRow:0
                                               bitsPerPixel:0];
}
