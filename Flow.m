#import "Flow.h"
#import <simd/simd.h>

#import "Bridge.h"

typedef bloodshot_FlowScene Scene;
typedef bloodshot_Liquid Liquid;
_Static_assert(sizeof(Scene) == 272 && offsetof(Scene, drops) == 80 && offsetof(Scene, ripples) == 208,
               "FlowScene must match the Metal fragment buffer");

static BOOL advance(Liquid *l, vector_float2 size, vector_float2 point, NSRect image, float dt, float idle) {
    bloodshot_Pair viewport = {size.x, size.y}, cursor = {point.x, point.y};
    bloodshot_Bounds mask = bloodRect(image);
    return bs_flow(l, &viewport, &cursor, &mask, dt, idle);
}

@interface FlowRenderer : NSObject
+ (instancetype)shared;
- (id<MTLCommandBuffer>)render:(Scene)scene into:(id<MTLTexture>)texture;
@end

// Adapter for the offscreen Metal test and the cross-revision benchmark.
@implementation FlowRenderer {
    bloodshot_Receiver *_renderer;
}
+ (instancetype)shared {
    static FlowRenderer *shared;
    if (!shared) {
        bs_register_flow();
        bloodshot_Receiver *obj = bs_renderer();
        if (!obj)
            return nil;
        shared = [FlowRenderer new];
        shared->_renderer = obj;
    }
    return shared;
}
- (id<MTLCommandBuffer>)render:(Scene)scene into:(id<MTLTexture>)texture {
    return (__bridge id<MTLCommandBuffer>)bs_render_flow(_renderer, &scene, (__bridge bloodshot_Texture *)texture);
}
@end

@implementation FlowChecks
+ (void)checkView {
    NSWindow *window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 960, 600)
                                                  styleMask:NSWindowStyleMaskBorderless
                                                    backing:NSBackingStoreBuffered defer:NO];
    NSView *parent = window.contentView;
    BloodFlow *view = (__bridge BloodFlow *)bs_hover_view((__bridge bloodshot_NativeView *)parent);
    NSCAssert(view && view.paused && view.hidden && !view.opaque && ![view hitTest:NSMakePoint(10, 10)],
              @"inactive Metal view must not draw or intercept clicks");
    view.durationScale = 1;
    [view moveTo:NSMakePoint(50, 180) avoiding:NSMakeRect(190, 10, 670, 490)];
    NSDate *deadline = [NSDate dateWithTimeIntervalSinceNow:5];
    while (view.paused && deadline.timeIntervalSinceNow > 0)
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.01]];
    NSCAssert(!view.paused && !view.hidden && !window.visible &&
                  NSEqualSizes(view.frame.size, NSMakeSize(256, 256)), @"cursor did not start the Metal tile");
    [NSNotificationCenter.defaultCenter postNotificationName:NSWindowDidResignKeyNotification object:window];
    NSCAssert(view.paused && view.hidden, @"background window kept the display link active");
    [view preview];
    NSCAssert(!view.paused, @"animation preview did not start");
    [view removeFromSuperview];
    NSCAssert(view.paused && view.hidden, @"detached Metal view kept drawing");
}
+ (void)checkHover:(NSRect)image output:(id<MTLTexture>)output {
    BOOL editor = !NSIsEmptyRect(image);
    // Exercise the same mask on a tile far from the editor origin.
    vector_float2 origin = editor ? (vector_float2){410, 275} : (vector_float2){0, 0};
    vector_float2 size = origin + (vector_float2){320, 180};
    NSRect mask = NSOffsetRect(image, origin.x, origin.y);
    uint32_t pixels[180][320];
    Liquid liquid = {0};
    for (int i = 0; i < 36; i++)
        advance(&liquid, size, origin + (vector_float2){18 + 4 * i, 65}, mask, 1.f / 60, 0);
    for (int pass = 0; pass < 2; pass++) {
        liquid.scene.viewport = (bloodshot_Quad){origin.x, origin.y, 320, 180};
        id<MTLCommandBuffer> commands = [FlowRenderer.shared render:liquid.scene into:output];
        [commands commit];
        [commands waitUntilCompleted];
        NSCAssert(commands.status == MTLCommandBufferStatusCompleted, @"GPU error: %@", commands.error);
        [output getBytes:pixels
             bytesPerRow:sizeof pixels[0]
              fromRegion:MTLRegionMake2D(0, 0, 320, 180)
             mipmapLevel:0];
        for (int y = 0; y < 180; y++)
            for (int x = 0; x < 320; x++)
                if (pass || NSPointInRect(NSMakePoint(x, y), image) || (editor && y > 95))
                    NSCAssert(!pixels[y][x],
                              @"Unexpected blood on the image, below the cursor or after fade");
        if (!pass) {
            NSCAssert(pixels[70][148], @"Missing cursor trail");
            NSCAssert(editor || pixels[179][230], @"Missing welcome wave");
            int frames = editor ? 15 : 64;
            vector_float2 last = {liquid.last.x, liquid.last.y};
            for (int i = 1; i <= frames; i++)
                NSCAssert(advance(&liquid, size, last, mask, 1.f / 60, i / 60.f) == (i < frames),
                          @"Incorrect end of hover animation");
            unsigned expected = editor ? 0 : 1;
            NSCAssert(liquid.bead == expected && liquid.ripple == expected, @"Unexpected drops or ripples");
        }
    }
}
+ (void)smoke {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device) {
        puts("Metal unavailable, skipped hover render");
        return;
    }
    [self checkView];
    NSCAssert(FlowRenderer.shared, @"Metal pipeline failed");
    MTLTextureDescriptor *desc =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                           width:320
                                                          height:180
                                                       mipmapped:NO];
    desc.usage = MTLTextureUsageRenderTarget;
    desc.storageMode = MTLStorageModeShared;
    id<MTLTexture> output = [device newTextureWithDescriptor:desc];
    [self checkHover:NSZeroRect output:output];
    [self checkHover:NSMakeRect(160, 35, 100, 92) output:output];
    puts("Metal welcome waves, cursor-only editor, image mask and fade OK");
}
@end
