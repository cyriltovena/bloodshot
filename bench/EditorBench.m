// One test executable for both source trees. Never activate the app, register
// shortcuts, take a screenshot, or write to the system pasteboard.
#define main bloodshotMain
#import "Mac.m"
#undef main
#import "Flow.m"
#import <mach/mach.h>
#import <sys/resource.h>
#import <libproc.h>

typedef struct {
    double clock, cpu;
} Stamp;

static Stamp stamp(void) {
    struct rusage r;
    NSCAssert(getrusage(RUSAGE_SELF, &r) == 0, @"getrusage");
    double cpu = r.ru_utime.tv_sec + r.ru_stime.tv_sec + (r.ru_utime.tv_usec + r.ru_stime.tv_usec) * 1e-6;
    return (Stamp){CACurrentMediaTime(), cpu};
}

static Stamp launched;

static void memory(const char *phase) {
    task_vm_info_data_t vm;
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    NSCAssert(task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &count) == KERN_SUCCESS,
              @"task_info");
    struct rusage_info_v4 usage;
    NSCAssert(proc_pid_rusage(getpid(), RUSAGE_INFO_V4, (rusage_info_t *)&usage) == 0, @"proc_pid_rusage");
    printf("mem %s %llu %llu %llu\n", phase, vm.phys_footprint, vm.resident_size,
           usage.ri_lifetime_max_phys_footprint);
}

static void measure(const char *phase, int count, void (^step)(int)) {
    Stamp start = stamp();
    for (int i = 0; i < count; ++i)
        @autoreleasepool {
            step(i);
        }
    Stamp end = stamp();
    printf("time %s %.9f %.9f %d\n", phase, end.clock - start.clock, end.cpu - start.cpu, count);
}

static void idle(const char *phase) {
    // Let deferred window layout and pasteboard work finish before sampling idle CPU.
    @autoreleasepool {
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.25]];
    }
    measure(phase, 1, ^(__unused int i) {
        [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:1.5]];
    });
    memory(phase);
}

static NSData *fixture(void) {
    NSBitmapImageRep *src = bitmap(3840, 2160, ^{
        fill(R(0, 0, 3840, 2160), 0, 0x141417);
        for (int y = 0; y < 9; ++y)
            for (int x = 0; x < 8; ++x) {
                fill(R(480 * x + 20, 240 * y + 20, 440, 200), 12, 0x262633 + (x + y) * 0x100);
                label(@"Local build", 480 * x + 48, 240 * y + 52, font(28), 0xfff0ef);
                fill(R(480 * x + 48, 240 * y + 136, 70 + 14 * (x + y), 12), 6, 0xd81735);
            }
    });
    return [src representationUsingType:NSBitmapImageFileTypePNG properties:@{}];
}

// This isolates one CPU step of the real animation. The native smoke test
// covers the shader on Metal. No drawable is submitted by this benchmark.
static void measureFlow(BOOL editor) {
    NSRect mask = editor ? R(500, 300, 450, 250) : NSZeroRect;
    Liquid liquid = {0};
    const int count = 120000;
    Stamp start = stamp();
    double trail = 0;
    for (int i = 0; i < count; ++i) {
        vector_float2 p = {12 + i % 600, 50 + (i / 80) % 70};
        advance(&liquid, (vector_float2){1020, 640}, p, mask, 1.f / 60, 0);
        trail += liquid.scene.drops[2].x + liquid.scene.pool.x;
    }
    Stamp end = stamp();
    NSCAssert(isfinite(trail) && trail > 0 && (editor ? !liquid.ripple : liquid.ripple > 0), @"bad trail");
    printf("time %s %.9f %.9f %d\n", editor ? "cursor" : "waves", end.clock - start.clock,
           end.cpu - start.cpu, count);
    printf("flow %s %.4f %u %u\n", editor ? "cursor" : "waves", trail / count, liquid.bead, liquid.ripple);
}

// Both hosts use the same event sequence and counters. Only access to the
// native controls differs on checkouts with the earlier Objective-C editor.
#ifdef BLOOD_EDITOR
@implementation NSView (Bench)
- (void)disableFlow { [self configureFlow:NO]; }
#else
@implementation App (Bench)
- (Editor *)newBenchmarkEditor {
    editor = [[Editor alloc] initWithFrame:R(0, 0, 1020, 640)];
    [self buildMenus];
    NSCAssert(!statusItem, @"unexpected status item");
    return editor;
}
@end
@implementation Editor (Bench)
- (void)disableFlow { flowEnabled = NO; }
- (NSPasteboard *)bsClipboard { return clipboard; }
- (void)setBsClipboard:(NSPasteboard *)board { clipboard = board; }
- (NSTextView *)bsWriter { return writer; }
- (NSArray<Mark *> *)bsMarks { return marks; }
- (NSArray<SceneButton *> *)bsTools { return tools; }
- (Mark *)bsPending { return pending; }
#endif
// Repeat the common load, pin and copy path in one running editor. Avoid
// including the pause for deferred AppKit work in the per-image timer.
- (void)benchmarkShots {
    self.bsClipboard = [NSPasteboard pasteboardWithUniqueName];
    [self disableFlow];
    NSUndoManager *undo = self.window.undoManager;
    undo.groupsByEvent = NO;
    NSData *png = [NSData dataWithContentsOfFile:@"fixture.png"];
    NSCAssert(png.length, @"no fixture");
    NSData *first = nil;
    for (int i = 1; i <= 12; ++i) {
        char phase[16];
        snprintf(phase, sizeof phase, "shot%02d", i);
        measure(phase, 1, ^(__unused int index) {
            [self loadImage:[[NSImage alloc] initWithData:png]];
            [self layoutSubtreeIfNeeded];
            NSBitmapImageRep *buffer = [self bitmapImageRepForCachingDisplayInRect:self.bounds];
            [self cacheDisplayInRect:self.bounds toBitmapImageRep:buffer];
            NSCAssert([self toolShortcut:'p'], @"no pin tool");
            [undo beginUndoGrouping];
            [self dragFrom:P(900, 300) to:P(900, 300)];
            [self.bsWriter insertText:@"Align this label" replacementRange:self.bsWriter.selectedRange];
            [self finishCard:YES];
            [undo endUndoGrouping];
            NSCAssert(self.bsMarks.count == 1 && [self.bsMarks.lastObject.text isEqual:@"Align this label"],
                      @"missing pin note");
            [self cacheDisplayInRect:self.bounds toBitmapImageRep:buffer];
            NSCAssert([self writeImage], @"copy failed");
            [self suspend];
        });
        @autoreleasepool {
            NSData *out = [self.bsClipboard dataForType:NSPasteboardTypePNG];
            if (!first)
                first = out;
            NSCAssert(first.length && [out isEqualToData:first], @"copy changed on image %d", i);
            [NSRunLoop.currentRunLoop runUntilDate:[NSDate dateWithTimeIntervalSinceNow:.1]];
        }
        memory(phase);
    }
    NSCAssert([first writeToFile:@"output.png" atomically:YES], @"missing PNG");
    [self.bsClipboard releaseGlobally];
    self.bsClipboard = nil;
    NSCAssert(!self.window.visible, @"benchmark window was visible");
}

- (void)benchmark {
    self.bsClipboard = [NSPasteboard pasteboardWithUniqueName];
    [self disableFlow]; // Measure the editor without a live cursor or display link.
    NSUndoManager *undo = self.window.undoManager;
    undo.groupsByEvent = NO;
    @autoreleasepool {
        NSData *png = [NSData dataWithContentsOfFile:@"fixture.png"];
        NSCAssert(png.length, @"no fixture");
        measure("load", 1, ^(__unused int i) {
            [self loadImage:[[NSImage alloc] initWithData:png]];
        });
        [self layoutSubtreeIfNeeded];
        [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:P(480, 120)]];
    }
    memory("loaded");
    measure("first_ruler", 1, ^(__unused int i) {
        NSCAssert([self toolShortcut:'s'], @"no spacing tool");
        NSCAssert(self.bsPending.length == 40, @"wrong gap");
    });
    memory("spacing");
    measure("hover", 2048, ^(int i) {
        NSPoint p = P(480 * (i % 7 + 1), 120 + 240 * (i % 9));
        [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:p]];
        NSCAssert(self.bsPending.length == 40, @"wrong ruler");
    });
    measure("sweep", 2048, ^(int i) {
        NSPoint p = P(480 + (i % 31) - 15, 120 + (i / 31) % 70);
        [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:p]];
        NSCAssert(self.bsPending.length == 40, @"wrong gap in horizontal sweep");
    });
    measure("flip", 120, ^(int i) {
        NSCAssert([self toolShortcut:'s'], @"no ruler flip");
        NSCAssert(self.bsPending.vertical == !(i % 2), @"wrong axis");
    });
    [self toolShortcut:'m'];
    memory("after_ruler");
    @autoreleasepool {
        NSBitmapImageRep *buffer = [self bitmapImageRepForCachingDisplayInRect:self.bounds];
        [self cacheDisplayInRect:self.bounds toBitmapImageRep:buffer];
    }
    memory("display");
    measure("warm_ruler", 1, ^(__unused int i) {
        NSCAssert([self toolShortcut:'s'] && self.bsPending.length == 40, @"wrong warm ruler");
    });
    memory("warm_spacing");
    measure("tracking", 120, ^(int i) {
        [self mouseMoved:[self mouseEvent:NSEventTypeMouseMoved atPixel:P(480, 40 + i)]];
        NSCAssert(self.bsPending.length == 40, @"lost the live ruler");
    });
    [self toolShortcut:'m'];
    [undo beginUndoGrouping];
    [self mouseDown:[self mouseEvent:NSEventTypeLeftMouseDown atPixel:P(30, 30)]];
    measure("drag", 2048, ^(int i) {
        [self mouseDragged:[self mouseEvent:NSEventTypeLeftMouseDragged atPixel:P(410 + i % 100, 220)]];
    });
    [self mouseUp:[self mouseEvent:NSEventTypeLeftMouseUp atPixel:P(457, 220)]];
    [undo endUndoGrouping];
    NSCAssert(NSWidth(self.source) == 427, @"wrong move rectangle");
    [undo beginUndoGrouping];
    [self dragFrom:P(50, 50) to:P(94, 50)];
    [undo endUndoGrouping];
    NSCAssert([self.offsetLabel isEqual:@"44 px →"], @"incorrect move");
    measure("shortcut", 240, ^(int i) {
        NSCAssert([self toolShortcut:"pabm"[i % 4]], @"missing shortcut");
    });
    const Tool palette[] = {Pin, Arrow, Frame, Move};
    const Tool *order = palette;
    measure("control", 240, ^(int i) {
        [self performControl:self.bsTools[order[i % 4]]];
    });
    [self toolShortcut:'p'];
    measure("annotate", 12, ^(int i) {
        [undo beginUndoGrouping];
        NSPoint p = P(330 + 930 * (i % 4), 350 + 720 * (i / 4));
        [self dragFrom:p to:p];
        for (NSString *piece in @[ @"Adjust ", @"this ", @"radius" ])
            [self.bsWriter insertText:piece replacementRange:self.bsWriter.selectedRange];
        [self finishCard:YES];
        NSCAssert(self.bsMarks.count == (NSUInteger)i + 1 &&
                      [self.bsMarks.lastObject.text isEqual:@"Adjust this radius"],
                  @"incorrect pin %d", i + 1);
        [undo endUndoGrouping];
    });
    NSCAssert(self.bsMarks.count == 12 && [self.bsMarks.lastObject.text isEqual:@"Adjust this radius"], @"lost a pin");
    memory("editing");
    @autoreleasepool {
        NSBitmapImageRep *buffer = [self bitmapImageRepForCachingDisplayInRect:self.bounds];
        [self cacheDisplayInRect:self.bounds toBitmapImageRep:buffer];
        measure("paint", 12, ^(__unused int i) {
            [self cacheDisplayInRect:self.bounds toBitmapImageRep:buffer];
        });
    }
    measure("copy", 3, ^(__unused int i) {
        NSCAssert([self writeImage], @"copy failed");
    });
    memory("copied");
    @autoreleasepool {
        NSData *bytes = [self.bsClipboard dataForType:NSPasteboardTypePNG];
        NSCAssert([bytes writeToFile:@"output.png" atomically:YES], @"missing PNG");
        [self.bsClipboard releaseGlobally];
        self.bsClipboard = nil;
        [self suspend];
    }
    idle("retained");
    NSCAssert(!self.window.visible, @"benchmark window was visible");
}
@end

static void benchmark(void) {
#ifdef BLOOD_EDITOR
    id<TestDelegate> owner = testApp();
    NSView *editor = held(owner, "bsEditor");
    NSCAssert(!held(owner, "bsStatusItem"), @"unexpected status item");
#else
    [NSApp finishLaunching];
    App *owner = [App new];
    NSApp.delegate = owner;
    Editor *editor = [owner newBenchmarkEditor];
#endif
    if ([NSProcessInfo.processInfo.arguments containsObject:@"--shots"]) {
        [owner prepareEditor];
        [editor benchmarkShots];
        return;
    }
    Stamp ready = stamp();
    printf("time menu_ready %.9f %.9f 1\n", ready.clock - launched.clock, ready.cpu - launched.cpu);
    idle("menus");
    measure("editor", 1, ^(__unused int i) {
        [owner prepareEditor];
        [editor layoutSubtreeIfNeeded];
    });
    memory("welcome");
    [editor benchmark];
    measureFlow(YES);
    measureFlow(NO);
    NSCAssert(NSApp.activationPolicy == NSApplicationActivationPolicyAccessory,
              @"test leaked");
}

int main(int argc, const char *argv[]) {
    launched = stamp();
    setlinebuf(stdout);
    @autoreleasepool {
        [NSApplication sharedApplication];
        if (argc == 2 && !strcmp(argv[1], "--fixture"))
            return [fixture() writeToFile:@"fixture.png" atomically:YES] ? 0 : 1;
        @try {
            benchmark();
            return 0;
        } @catch (NSException *exception) {
            fprintf(stderr, "%s\n", exception.reason.UTF8String);
            return 1;
        }
    }
}
