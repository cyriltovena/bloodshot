#import "Flow.h"
#import <simd/simd.h>

#import "Bridge.h"

typedef bloodshot_FlowScene Scene;
typedef bloodshot_Liquid Liquid;
_Static_assert(sizeof(Scene) == 272 && offsetof(Scene, drops) == 80 && offsetof(Scene, ripples) == 208,
               "FlowScene must match the Metal fragment buffer");

static float clamp(float x, float low, float high) { return fminf(high, fmaxf(low, x)); }

static BOOL advance(Liquid *l, vector_float2 size, vector_float2 point, NSRect image, float dt, float idle) {
    bloodshot_Pair viewport = {size.x, size.y}, cursor = {point.x, point.y};
    bloodshot_Bounds mask = bloodRect(image);
    return bs_flow(l, &viewport, &cursor, &mask, dt, idle);
}

@interface FlowRenderer : NSObject
+ (instancetype)shared;
- (id<MTLCommandBuffer>)render:(Scene)scene into:(id<MTLTexture>)texture;
@end

@implementation FlowRenderer {
    id<MTLRenderPipelineState> pipeline;
    id<MTLCommandQueue> queue;
}
+ (instancetype)shared {
    static FlowRenderer *renderer;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        renderer = [FlowRenderer new];
    });
    return renderer;
}
- (instancetype)init {
    if (!(self = [super init]))
        return nil;
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    NSURL *url = [NSBundle.mainBundle URLForResource:@"Flow" withExtension:@"metal"];
    NSError *error = nil;
    NSString *source =
        url ? [NSString stringWithContentsOfURL:url encoding:NSUTF8StringEncoding error:&error] : nil;
    id<MTLLibrary> library = source ? [device newLibraryWithSource:source options:nil error:&error] : nil;
    if (library) {
        MTLRenderPipelineDescriptor *desc = [MTLRenderPipelineDescriptor new];
        desc.vertexFunction = [library newFunctionWithName:@"triangle"];
        desc.fragmentFunction = [library newFunctionWithName:@"illuminate"];
        desc.colorAttachments[0].pixelFormat = MTLPixelFormatBGRA8Unorm;
        pipeline = [device newRenderPipelineStateWithDescriptor:desc error:&error];
        queue = [device newCommandQueueWithMaxCommandBufferCount:2];
    }
    if (!pipeline || !queue) {
        NSLog(@"Blood Flow unavailable: %@", error.localizedDescription ?: @"missing Metal device or shader");
        return nil;
    }
    return self;
}
- (id<MTLCommandBuffer>)render:(Scene)scene into:(id<MTLTexture>)texture {
    scene.pixel = (bloodshot_Pair){scene.viewport.z / texture.width, scene.viewport.w / texture.height};
    BOOL editor = scene.image.z > 0;
    MTLRenderPassDescriptor *pass = [MTLRenderPassDescriptor renderPassDescriptor];
    pass.colorAttachments[0].texture = texture;
    pass.colorAttachments[0].loadAction = editor ? MTLLoadActionClear : MTLLoadActionDontCare;
    pass.colorAttachments[0].clearColor = MTLClearColorMake(0, 0, 0, 0);
    pass.colorAttachments[0].storeAction = MTLStoreActionStore;
    id<MTLCommandBuffer> commands = [queue commandBuffer];
    id<MTLRenderCommandEncoder> encoder = [commands renderCommandEncoderWithDescriptor:pass];
    [encoder setRenderPipelineState:pipeline];
    [encoder setFragmentBytes:&scene length:sizeof scene atIndex:0];
    if (editor) {
        // Clear the previous trail but shade only the three beads and their halos.
        CGRect trail = CGRectNull;
        for (int i = 0; i < 3; i++) {
            CGPoint p = CGPointMake(scene.drops[i].x - scene.viewport.x, scene.drops[i].y - scene.viewport.y);
            trail = CGRectUnion(trail, CGRectMake(p.x - 40, p.y - 40, 80, 80));
        }
        CGAffineTransform scale = CGAffineTransformMakeScale(1 / scene.pixel.x, 1 / scene.pixel.y);
        CGRect pixels = CGRectIntegral(CGRectApplyAffineTransform(trail, scale));
        pixels = CGRectIntersection(pixels, CGRectMake(0, 0, texture.width, texture.height));
        if (!CGRectIsEmpty(pixels))
            [encoder setScissorRect:(MTLScissorRect){pixels.origin.x, pixels.origin.y, pixels.size.width,
                                                     pixels.size.height}];
    }
    [encoder drawPrimitives:MTLPrimitiveTypeTriangle vertexStart:0 vertexCount:3];
    [encoder endEncoding];
    return commands;
}
@end

@implementation BloodFlow {
    FlowRenderer *renderer;
    Liquid liquid;
    vector_float2 point;
    NSRect protectedImage;
    CFTimeInterval lastFrame, lastMove, previewStart;
    BOOL lifted;
}
+ (instancetype)underControlsOf:(NSView *)view {
    id<MTLDevice> device = MTLCreateSystemDefaultDevice();
    if (!device)
        return nil;
    BloodFlow *flow = [[self alloc] initWithFrame:view.bounds device:device];
    flow.paused = YES;
    flow.hidden = YES;
    flow.durationScale = 1;
    flow.preferredFramesPerSecond = 60;
    flow.autoResizeDrawable = NO;
    flow.layer.opaque = NO;
    ((CAMetalLayer *)flow.layer).maximumDrawableCount = 2;
    flow.accessibilityElement = NO;
    flow.autoresizingMask = NSViewWidthSizable | NSViewHeightSizable;
    [view addSubview:flow positioned:NSWindowBelow relativeTo:nil];
    // Compile once off the UI thread. Disabled effects need no shader or render loop.
    dispatch_async(dispatch_get_global_queue(QOS_CLASS_USER_INITIATED, 0), ^{
        FlowRenderer *ready = [FlowRenderer shared];
        dispatch_async(dispatch_get_main_queue(), ^{
            flow->renderer = ready;
            if (ready && flow->lastMove)
                [flow start];
        });
    });
    return flow;
}
- (BOOL)isOpaque {
    return NO;
}
- (NSView *)hitTest:(NSPoint)p {
    return nil;
}
- (void)viewWillMoveToWindow:(NSWindow *)window {
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    if (self.window) {
        [self stop];
        [center removeObserver:self name:NSWindowDidResignKeyNotification object:self.window];
        [center removeObserver:self name:NSWindowWillCloseNotification object:self.window];
    }
    [super viewWillMoveToWindow:window];
    if (window) {
        [center addObserver:self
                   selector:@selector(windowInactive:)
                       name:NSWindowDidResignKeyNotification
                     object:window];
        [center addObserver:self
                   selector:@selector(windowInactive:)
                       name:NSWindowWillCloseNotification
                     object:window];
    }
}
- (void)windowInactive:(NSNotification *)note {
    [self stop];
}
- (void)setFrameSize:(NSSize)size {
    if (lastMove && !NSEqualSizes(size, self.frame.size))
        [self stop];
    [super setFrameSize:size];
}
- (void)stop {
    self.paused = YES;
    self.hidden = YES;
    lastMove = lastFrame = previewStart = 0;
    liquid = (Liquid){0};
}
- (void)start {
    if (!renderer || !self.paused || !self.window || NSIsEmptyRect(self.bounds))
        return;
    CGFloat w = NSWidth(self.bounds), h = NSHeight(self.bounds);
    CGFloat scale = MIN(self.window.backingScaleFactor, sqrt(2400000 / (w * h)));
    self.drawableSize = CGSizeMake(ceil(w * scale), ceil(h * scale));
    self.hidden = NO;
    self.paused = NO;
}
- (void)moveTo:(NSPoint)p avoiding:(NSRect)image {
    if (NSPointInRect(p, image)) {
        [self lift];
        return;
    }
    // The editor only paints three beads. Keep a small Retina surface around
    // the cursor and move it before the trail can reach its edge.
    if (!NSIsEmptyRect(image)) {
        NSSize size = self.superview.bounds.size;
        CGFloat w = MIN(256, size.width), h = MIN(256, size.height);
        if (!NSEqualSizes(self.frame.size, NSMakeSize(w, h)) ||
            !NSPointInRect(p, NSInsetRect(self.frame, 48, 48))) {
            self.autoresizingMask = NSViewNotSizable;
            self.frame = NSMakeRect(round(clamp(p.x - w / 2, 0, size.width - w)),
                                    round(clamp(p.y - h / 2, 0, size.height - h)), w, h);
        }
    }
    CFTimeInterval now = CACurrentMediaTime();
    if (lifted || now - lastMove > .15)
        liquid.connected = NO;
    lifted = NO;
    point = (vector_float2){p.x, p.y};
    protectedImage = image;
    lastMove = now;
    [self start];
}
- (void)lift {
    lifted = YES;
}
- (void)preview {
    [self stop];
    previewStart = lastMove = CACurrentMediaTime();
    protectedImage = NSZeroRect;
    [self start];
}
- (void)drawRect:(NSRect)rect {
    if (self.paused)
        return;
    CFTimeInterval now = CACurrentMediaTime();
    BOOL editor = !NSIsEmptyRect(protectedImage);
    NSRect canvas = editor ? self.superview.bounds : self.bounds;
    vector_float2 size = {NSWidth(canvas), NSHeight(canvas)};
    if (previewStart) {
        float t = clamp((now - previewStart) / self.durationScale, 0, 1);
        point = (vector_float2){size.x * (.82f - .72f * t), size.y * .71f - 4 * sinf(t * M_PI * 2)};
        lastMove = now;
        if (t >= 1)
            previewStart = 0;
    }
    float idle = (now - lastMove) / self.durationScale;
    float dt = lastFrame ? clamp((now - lastFrame) / self.durationScale, .001, .04) : 1.f / 60;
    lastFrame = now;
    if (!advance(&liquid, size, point, protectedImage, dt, idle)) {
        [self stop];
        return;
    }
    if (editor) {
        NSRect r = self.frame;
        liquid.scene.viewport = (bloodshot_Quad){NSMinX(r), NSMinY(r), NSWidth(r), NSHeight(r)};
    }
    id<CAMetalDrawable> drawable = self.currentDrawable;
    if (!drawable)
        return;
    id<MTLCommandBuffer> commands = [renderer render:liquid.scene into:drawable.texture];
    [commands presentDrawable:drawable];
    [commands commit];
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
