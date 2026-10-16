#import <AppKit/AppKit.h>
#import <dlfcn.h>

int main(void) { @autoreleasepool {
    void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
    int (*connection)(void) = dlsym(sky, "SLSMainConnectionID");
    CFArrayRef (*copyDisplays)(int) = dlsym(sky, "SLSCopyManagedDisplaySpaces");
    CGAffineTransform (*getTransform)(int, uint64_t, uint32_t *) = dlsym(sky, "SLSSpaceGetTransform");
    CGError (*getZoom)(int, CGDirectDisplayID, CGPoint *, double *, bool *) = dlsym(sky, "SLSGetZoomParametersForDisplay");
    if (!connection || !copyDisplays || !getTransform || !getZoom) return 1;
    int cid = connection();
    NSArray *displays = CFBridgingRelease(copyDisplays(cid));
    for (NSScreen *screen in NSScreen.screens) {
        CGDirectDisplayID display = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
        CFUUIDRef uuid = CGDisplayCreateUUIDFromDisplayID(display);
        NSString *identifier = CFBridgingRelease(CFUUIDCreateString(NULL, uuid));
        CFRelease(uuid);
        CGPoint center = CGPointZero; double scale = 0; bool enabled = false;
        CGError zoomError = getZoom(cid, display, &center, &scale, &enabled);
        printf("display=%u builtin=%d zoomError=%d zoom=%g center=(%g,%g) enabled=%d\n", display, CGDisplayIsBuiltin(display), zoomError, scale, center.x, center.y, enabled);
        for (NSDictionary *item in displays) {
            if (![item[@"Display Identifier"] isEqual:identifier] && ![item[@"Display Identifier"] isEqual:@"Main"] && ![item[@"DisplayIdentifier"] isEqual:identifier]) continue;
            NSDictionary *current = item[@"Current Space"];
            if (!current) { NSLog(@"Space keys: %@", item.allKeys); continue; }
            uint64_t sid = [current[@"ManagedSpaceID"] unsignedLongLongValue];
            uint32_t options = 0;
            CGAffineTransform t = getTransform(cid, sid, &options);
            printf("  space=%llu options=%u transform=[%g %g %g %g %g %g]\n", sid, options, t.a,t.b,t.c,t.d,t.tx,t.ty);
        }
    }
} return 0; }
