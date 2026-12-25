// Offscreen command buffers from the production pipeline. No CAMetalLayer
// presentation, window server composition or screen capture.
#import "Flow.m"

static void measure(id<MTLDevice> device, FlowRenderer *renderer, BOOL editor) {
    const vector_float2 size = {1020, 640};
    const NSRect image = editor ? NSMakeRect(240, 40, 740, 540) : NSZeroRect;
    const CGFloat scale = sqrt(2400000.0 / (size.x * size.y));
    NSUInteger width = editor ? 512 : ceil(size.x * scale);
    NSUInteger height = editor ? 512 : ceil(size.y * scale);
    MTLTextureDescriptor *desc =
        [MTLTextureDescriptor texture2DDescriptorWithPixelFormat:MTLPixelFormatBGRA8Unorm
                                                           width:width
                                                          height:height
                                                       mipmapped:NO];
    desc.usage = MTLTextureUsageRenderTarget;
    desc.storageMode = MTLStorageModeShared;
    id<MTLTexture> output = [device newTextureWithDescriptor:desc];
    NSCAssert(output, @"Missing Metal texture");
    Liquid liquid = {0};
    const char *mode = editor ? "cursor" : "welcome";
    for (int i = 0; i < 264; ++i) {
        @autoreleasepool {
            const vector_float2 point = {128.f + 64.f * sinf(i * .05f), 120.f + 42.f * cosf(i * .06f)};
            advance(&liquid, size, point, image, 1.f / 60, 0);
            if (editor)
                liquid.scene.viewport = (__typeof__(liquid.scene.viewport)){0, 0, 256, 256};
            id<MTLCommandBuffer> commands = [renderer render:liquid.scene into:output];
            [commands commit];
            [commands waitUntilCompleted];
            NSCAssert(commands.status == MTLCommandBufferStatusCompleted, @"Metal failed: %@", commands.error);
            if (i < 24)
                continue;
            double seconds = commands.GPUEndTime - commands.GPUStartTime;
            NSCAssert(seconds > 0 && isfinite(seconds), @"No GPU timestamps");
            printf("%s %lu %lu %d %.6f\n", mode, width, height, i - 24, seconds * 1e6);
        }
    }
    NSMutableData *frame = [NSMutableData dataWithLength:width * height * 4];
    [output getBytes:frame.mutableBytes bytesPerRow:width * 4 fromRegion:MTLRegionMake2D(0, 0, width, height)
         mipmapLevel:0];
    NSString *filename = [NSString stringWithFormat:@"%s.bgra", mode];
    NSCAssert([frame writeToFile:filename atomically:YES], @"Frame save");
}

int main(void) {
    @autoreleasepool {
        id<MTLDevice> device = MTLCreateSystemDefaultDevice();
        FlowRenderer *renderer = FlowRenderer.shared;
        if (!device || !renderer) {
            fprintf(stderr, "A working Metal device is required.\n");
            return 1;
        }
        @autoreleasepool {
            measure(device, renderer, YES);
        }
        measure(device, renderer, NO);
    }
    return 0;
}
