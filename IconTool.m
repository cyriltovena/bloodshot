// Build the ICNS artwork and monochrome status image at their native sizes.
#import "Icon.h"

static void writeIcon(NSString *file, int size, BOOL small) {
    NSBitmapImageRep *rep = [[NSBitmapImageRep alloc] initWithBitmapDataPlanes:NULL
                                                                    pixelsWide:size
                                                                    pixelsHigh:size
                                                                 bitsPerSample:8
                                                               samplesPerPixel:4
                                                                      hasAlpha:YES
                                                                      isPlanar:NO
                                                                colorSpaceName:NSDeviceRGBColorSpace
                                                                   bytesPerRow:0
                                                                  bitsPerPixel:0];
    [NSGraphicsContext saveGraphicsState];
    NSGraphicsContext.currentContext = [NSGraphicsContext graphicsContextWithBitmapImageRep:rep];
    drawBloodshotIcon(NSMakeRect(0, 0, size, size), small, 1);
    [NSGraphicsContext restoreGraphicsState];
    if (![[rep representationUsingType:NSBitmapImageFileTypePNG properties:@{}] writeToFile:file
                                                                                 atomically:YES])
        exit(1);
}
int main(void) {
    @autoreleasepool {
        for (int scale = 1; scale <= 2; scale++) {
            NSString *suffix = scale == 1 ? @"" : @"@2x";
            writeIcon([NSString stringWithFormat:@"build/Status%@.png", suffix], 20 * scale, YES);
            for (NSNumber *n in @[ @16, @32, @128, @256, @512 ])
                writeIcon(
                    [NSString stringWithFormat:@"build/Bloodshot.iconset/icon_%@x%@%@.png", n, n, suffix],
                    n.intValue * scale, NO);
        }
    }
}
