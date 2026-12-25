#import <AppKit/AppKit.h>

// Keep AppKit's named font weights, string attributes and paragraph styles
// on the Cocoa side. The caller uses these values in one draw or layout pass.
static NSDictionary *attributes(NSFont *font, NSColor *color) {
    return @{NSFontAttributeName: font, NSForegroundColorAttributeName: color};
}

NSDictionary *BSMono(CGFloat size, NSColor *color) {
    return attributes([NSFont monospacedSystemFontOfSize:size weight:NSFontWeightMedium], color);
}

NSDictionary *BSMedium(CGFloat size, NSColor *color) {
    return attributes([NSFont systemFontOfSize:size weight:NSFontWeightMedium], color);
}

NSDictionary *BSSemibold(CGFloat size, NSColor *color) {
    return attributes([NSFont systemFontOfSize:size weight:NSFontWeightSemibold], color);
}

NSDictionary *BSParagraph(CGFloat size, NSTextAlignment alignment) {
    NSMutableParagraphStyle *paragraph = [NSMutableParagraphStyle new];
    paragraph.alignment = alignment;
    return @{NSFontAttributeName: [NSFont systemFontOfSize:size weight:NSFontWeightMedium],
             NSParagraphStyleAttributeName: paragraph,
             NSForegroundColorAttributeName: NSColor.whiteColor};
}

NSSize BSNoteSize(NSString *text, CGFloat size, CGFloat width) {
    if ([text hasSuffix:@"\n"])
        text = [text stringByAppendingString:@" "];
    return [text boundingRectWithSize:NSMakeSize(width, CGFLOAT_MAX)
                              options:NSStringDrawingUsesLineFragmentOrigin | NSStringDrawingUsesFontLeading
                           attributes:@{NSFontAttributeName: [NSFont systemFontOfSize:size weight:NSFontWeightMedium]}].size;
}

NSString *BSString(const uint8_t *bytes, size_t length) {
    return [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
}

// Preserve the six significant digits used for fractional gap targets.
int BSDecimal(double value, uint8_t *out, size_t size) {
    return snprintf((char *)out, size, "%g", value);
}
