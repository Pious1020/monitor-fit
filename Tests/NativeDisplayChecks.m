// Checks validation without changing any display settings.
#import "NativeDisplayBridge.h"
#import <AppKit/AppKit.h>
#import <math.h>

int main(void) { @autoreleasepool {
    NSError *error = nil;
    NSCAssert([[MFNativeDisplayControl alloc] initWithDisplayID:0 error:&error] == nil && error != nil, @"Reject invalid display IDs");
    for (NSScreen *screen in NSScreen.screens) {
        CGDirectDisplayID displayID = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
        error = nil;
        MFNativeDisplayControl *control = [[MFNativeDisplayControl alloc] initWithDisplayID:displayID error:&error];
        if (CGDisplayIsBuiltin(displayID)) { NSCAssert(control == nil, @"Never change the built-in screen"); continue; }
        if (!control) continue;
        double original = control.currentScale;
        NSCAssert(![control setScale:NAN error:&error], @"Reject NaN without writing");
        NSCAssert(![control setScale:control.minimumScale-0.01 error:&error], @"Reject below-range scale without writing");
        NSCAssert(![control setScale:control.maximumScale+0.01 error:&error], @"Reject above-range scale without writing");
        NSCAssert(control.currentScale == original, @"Validation must not change the display");
    }
    puts("Passed: invalid display, built-in exclusion, nonfinite and out-of-range rejection; no display settings changed.");
} }
