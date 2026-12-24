#import "Flow.h"
#import <simd/simd.h>

typedef struct {
    vector_float2 size, pixel;
    vector_float4 viewport, image, pool, contact;
    vector_float4 drops[8], ripples[4];
} Scene;

typedef struct {
    Scene scene;
    vector_float2 velocity[8], last;
    BOOL landed[8];
    float level, rise, travel, energy, waveSpeed[2];
    unsigned bead, ripple;
    BOOL connected;
} Liquid;

static const float cursorFadeTime = .25f, settleTime = 1.06f;

static float clamp(float x, float low, float high) { return fminf(high, fmaxf(low, x)); }

// Use a damped spring for the level and the first two standing waves, as in Leech.
static float spring(float x, float target, float *speed, float frequency, float damping, float dt) {
    *speed += ((target - x) * frequency * frequency - *speed * damping) * dt;
    return x + *speed * dt;
}

static void advance(Liquid *l, vector_float2 size, vector_float2 point, NSRect image, float dt, float idle) {
    Scene *s = &l->scene;
    s->size = size;
    s->viewport = (vector_float4){0, 0, size.x, size.y};
    s->image = (vector_float4){NSMinX(image), NSMinY(image), NSMaxX(image), NSMaxY(image)};
    BOOL editor = !NSIsEmptyRect(image);
    if (!l->connected) {
        s->contact.x = point.x;
        l->last = point;
        l->travel = 0;
        for (int i = 0; i < 3; i++)
            s->drops[i].xy = point;
        l->connected = YES;
    }
    vector_float2 delta = point - l->last;
    float distance = simd_length(delta);
    l->last = point;

    float pressure = clamp((cursorFadeTime - idle) * 5, 0, 1);
    s->pool.z += dt;
    s->pool.w = clamp((settleTime - idle) / .64f, 0, 1);
    l->energy = fmaxf(l->energy * expf(-dt * 2.7f), clamp(distance / (dt * 370), 0, 1));

    // The editor keeps only the three beads attached to the pointer.
    float radius = (editor ? 6.5f : 8.5f) * pressure * (.62f + .38f * l->energy);
    for (int i = 0; i < 3; i++) {
        vector_float4 *drop = &s->drops[i];
        vector_float2 goal = i ? s->drops[i - 1].xy : point + (vector_float2){0, 5 + 9 * (1 - pressure)};
        drop->xy += (goal - drop->xy) * (1 - expf(-dt * (i ? 40 : 75)));
        drop->z = radius * (1 - .27f * i);
        drop->w = 1 + .10f * i;
    }
    if (editor)
        return;

    float depth = fminf(108, size.y * .155f);
    float amplitude = fminf(15, size.y * .055f);
    float target = idle < .38f ? .18f + .82f * l->energy : 0;
    l->level = spring(l->level, target, &l->rise, 10, 14, dt);
    s->pool.x = size.y - (depth + 12) * l->level + 12;
    s->pool.y = amplitude * l->level;
    s->contact.x += (point.x - s->contact.x) * (1 - expf(-dt * 14));
    float near = clamp(1 - fabsf(point.y - s->pool.x) / 160, 0, 1);
    s->contact.y += ((.44f + near * .88f) * pressure - s->contact.y) * (1 - expf(-dt * 19));
    float kick = clamp((delta.y + delta.x * .22f) * .036f, -1.5, 1.5);
    float x = M_PI * point.x / size.x;
    l->waveSpeed[0] = clamp(l->waveSpeed[0] + kick * cosf(x), -3, 3);
    l->waveSpeed[1] = clamp(l->waveSpeed[1] + kick * cosf(2 * x), -2, 2);
    s->contact.z = spring(s->contact.z, 0, l->waveSpeed, 5, 3, dt);
    s->contact.w = spring(s->contact.w, 0, l->waveSpeed + 1, 8, 4, dt);

    // Shed a drop by distance, independent of the number of mouse events.
    l->travel += distance;
    BOOL release = idle > .085f && l->travel > 34;
    if ((release || l->travel > 108 + (l->bead % 3) * 19) && point.y < s->pool.x - 12) {
        unsigned i = 3 + l->bead++ % 5;
        s->drops[i] = simd_make_float4(s->drops[2].xy, 3.4f + (i % 3) * .95f, 1);
        l->landed[i] = NO;
        l->velocity[i] = (vector_float2){clamp(delta.x / dt * .09f, -95, 95), 12};
        l->travel = 0;
    }
    for (int i = 0; i < 4; i++)
        s->ripples[i].y += dt;
    for (int i = 3; i < 8; i++) {
        vector_float4 *drop = &s->drops[i];
        if (drop->z <= 0)
            continue;
        l->velocity[i].y += 1900 * dt;
        drop->xy += l->velocity[i] * dt;
        drop->w = 1 + fminf(.85f, l->velocity[i].y * .0012f);
        // Keep the drop until it is below even the lowest part of the wave.
        if (drop->y >= s->pool.x && !l->landed[i]) {
            s->ripples[l->ripple++ % 4] = (vector_float4){drop->x, 0, drop->z * .19f, 0};
            l->landed[i] = YES;
        }
        if (drop->y > s->pool.x + 48)
            drop->z = 0;
    }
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
    scene.pixel = scene.viewport.zw / (vector_float2){texture.width, texture.height};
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
            vector_float2 p = scene.drops[i].xy - scene.viewport.xy;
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
    if (idle >= (NSIsEmptyRect(protectedImage) ? settleTime : cursorFadeTime)) {
        [self stop];
        return;
    }
    float dt = lastFrame ? clamp((now - lastFrame) / self.durationScale, .001, .04) : 1.f / 60;
    lastFrame = now;
    advance(&liquid, size, point, protectedImage, dt, idle);
    if (editor) {
        NSRect r = self.frame;
        liquid.scene.viewport = (vector_float4){NSMinX(r), NSMinY(r), NSWidth(r), NSHeight(r)};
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
        liquid.scene.viewport = (vector_float4){origin.x, origin.y, 320, 180};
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
            int frames = ceilf((editor ? cursorFadeTime : settleTime) * 60);
            for (int i = 1; i <= frames; i++)
                advance(&liquid, size, liquid.last, mask, 1.f / 60, i / 60.f);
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
