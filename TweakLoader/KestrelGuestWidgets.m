//
//  KestrelGuestWidgets.m
//  Kestrel OS
//
//  Draws the widgets that come with an app while the app is open, for
//  Kestrel's Home Screen (GuestWidgets/KestrelWidgets.swift does the drawing).
//  Off unless the switch in Settings > Home Screen is on. If the app ends while
//  its widgets are being drawn, twice in a row, they aren't tried again until
//  that is asked for in Settings, so they can't keep the app from working.
//
#import <Foundation/Foundation.h>
#import <UIKit/UIKit.h>
#include <TargetConditionals.h>
#include <dlfcn.h>
#include <mach-o/dyld.h>
#import <objc/runtime.h>
#import "../LiveContainer/utils.h"

static NSString *folder;            // where this app's pictures go
static NSBundle *drawing;           // the extension being drawn, seen as the main bundle meanwhile
static NSMutableArray<NSBundle *> *waiting;
static BOOL isInside;               // while its own code runs
static void (*engineDraw)(const void *, const char *, void (*)(const char *), void (*)(bool), void (*)(int));
static int (*engineHook)(const void *, void (*)(const char *));
static NSDate *lastDrawn;

static NSString *marker(void) { return [folder stringByAppendingPathComponent:@"drawing"]; }

static void note(NSString *text) {
    void (*log)(NSString *) = dlsym(RTLD_DEFAULT, "ZCWriteDiagnosticLog");
    if (log) log([@"guest widgets: " stringByAppendingString:text]);
}
static void noteC(const char *text) { note(@(text)); }

static NSString *hostFrameworks(void) {
    NSString *bundle = NSUserDefaults.lcMainBundle.bundlePath;
    if (NSUserDefaults.isLiveProcess) bundle = bundle.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
    return [bundle stringByAppendingPathComponent:@"Frameworks"];
}

@interface NSBundle (KestrelGuestWidgets)
@end
@implementation NSBundle (KestrelGuestWidgets)
/// A widget's pictures and texts are in its own bundle, which is the main one
/// when iPadOS runs it.
+ (NSBundle *)kestrel_widgetMainBundle {
    return isInside && NSThread.isMainThread ? drawing : [self kestrel_widgetMainBundle];
}
@end

static void drawNext(void);
static void scope(bool on) { isInside = on; }

static void drawn(int count) {
    dispatch_async(dispatch_get_main_queue(), ^{
        note([NSString stringWithFormat:@"%@ gave %d", drawing.bundlePath.lastPathComponent, count]);
        drawing = nil;
        drawNext();
    });
}

static void drawNext(void) {
    NSBundle *next = waiting.firstObject;
    if (!next) {
        [NSFileManager.defaultManager removeItemAtPath:marker() error:nil];
        lastDrawn = NSDate.date;
        return;
    }
    [waiting removeObjectAtIndex:0];
    NSString *path = next.executablePath;
    void *handle = dlopen(path.fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
    if (!handle) {
        note([NSString stringWithFormat:@"%@ can't be opened: %s", next.bundlePath.lastPathComponent, dlerror() ?: ""]);
        drawNext();
        return;
    }
    const void *header = NULL;
    for (uint32_t i = _dyld_image_count(); i > 0 && !header; i--) {
        const char *name = _dyld_get_image_name(i - 1);
        if (name && strstr(name, next.bundlePath.lastPathComponent.fileSystemRepresentation)) header = _dyld_get_image_header(i - 1);
    }
    if (!header || (engineHook(header, noteC) == 0 && !objc_getAssociatedObject(next, "hooked"))) {
        note(@"nothing to draw in it");
        drawNext();
        return;
    }
    objc_setAssociatedObject(next, "hooked", @YES, OBJC_ASSOCIATION_RETAIN);
    drawing = next;
    engineDraw(header, [folder stringByAppendingPathComponent:next.bundlePath.lastPathComponent].fileSystemRepresentation, noteC, scope, drawn);
}

static void start(void) {
    if (drawing || waiting.count || (lastDrawn && -lastDrawn.timeIntervalSinceNow < 900)) return;
    NSFileManager *files = NSFileManager.defaultManager;
    int ended = [NSString stringWithContentsOfFile:marker() encoding:NSUTF8StringEncoding error:nil].intValue;
    if (ended >= 2) {
        note(@"left alone, because the app ended twice while drawing them");
        return;
    }
    if (!engineDraw) {
        void *engine = dlopen([hostFrameworks() stringByAppendingPathComponent:@"KestrelWidgets.framework/KestrelWidgets"].fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
        engineHook = engine ? dlsym(engine, "kestrel_widgets_hook") : NULL;
        engineDraw = engine ? dlsym(engine, "kestrel_widgets_draw") : NULL;
        if (!engineDraw || !engineHook) {
            note([NSString stringWithFormat:@"the engine can't be opened: %s", dlerror() ?: ""]);
            engineDraw = NULL;
            return;
        }
        method_exchangeImplementations(class_getClassMethod(NSBundle.class, @selector(mainBundle)),
                                       class_getClassMethod(NSBundle.class, @selector(kestrel_widgetMainBundle)));
    }
    static NSArray<NSBundle *> *all;
    if (!all) {
        NSMutableArray *found = [NSMutableArray new];
        NSString *plugins = NSBundle.mainBundle.builtInPlugInsPath;
        for (NSString *name in [files contentsOfDirectoryAtPath:plugins error:nil]) {
            NSBundle *bundle = [name.pathExtension isEqualToString:@"appex"] ? [NSBundle bundleWithPath:[plugins stringByAppendingPathComponent:name]] : nil;
            NSDictionary *extension = [bundle objectForInfoDictionaryKey:@"NSExtension"];
            if ([extension[@"NSExtensionPointIdentifier"] isEqual:@"com.apple.widgetkit-extension"]) [found addObject:bundle];
        }
        all = found;
    }
    if (!all.count) return;
    [files createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
    [@(ended + 1).stringValue writeToFile:marker() atomically:NO encoding:NSUTF8StringEncoding error:nil];
    waiting = all.mutableCopy;
    drawNext();
}

__attribute__((constructor))
static void KestrelGuestWidgetsInit(void) {
#if !TARGET_OS_SIMULATOR
    if (!NSUserDefaults.guestAppInfo || ![NSUserDefaults.lcSharedDefaults boolForKey:@"KestrelGuestWidgets"]) return;
    const char *home = getenv("LC_HOME_PATH");
    if (!home) return;
    NSString *shared = [@(home) stringByAppendingPathComponent:@"Documents/Kestrel/AppWidgets"];
    [NSNotificationCenter.defaultCenter addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:NSOperationQueue.mainQueue
                                                usingBlock:^(NSNotification *notification) {
        folder = [shared stringByAppendingPathComponent:NSBundle.mainBundle.bundlePath.lastPathComponent];
        // The app gets to open first.
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 5 * NSEC_PER_SEC), dispatch_get_main_queue(), ^{ start(); });
    }];
#endif
}
