// Loaded only by an explicitly approved future Dock experiment.
// No desktop, window, display setting, persistent binding, or security mutation.
#import <AppKit/AppKit.h>
#import <dlfcn.h>

__attribute__((constructor)) static void MFCheckDockConnection(void) {
    @autoreleasepool {
        if (![NSBundle.mainBundle.bundleIdentifier isEqualToString:@"com.apple.dock"] ||
            ![NSBundle.mainBundle.bundlePath isEqualToString:@"/System/Library/CoreServices/Dock.app"]) {
            NSLog(@"[MonitorFitDockProbe] Refusing execution outside the system Dock.");
            return;
        }
        // Dock already owns this connection. Never claim universal ownership,
        // change entitlements, patch Dock data, or grant another process rights.
        dispatch_async(dispatch_get_main_queue(), ^{
            void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY);
            int (*connection)(void)=dlsym(sky,"SLSMainConnectionID");
            uint64_t (*create)(int,uint32_t,CFDictionaryRef)=dlsym(sky,"SLSSpaceCreate");
            void (*destroy)(int,uint64_t)=dlsym(sky,"SLSSpaceDestroy");
            CGAffineTransform (*get)(int,uint64_t,uint32_t *)=dlsym(sky,"SLSSpaceGetTransform");
            void (*set)(int,uint64_t,CGAffineTransform,uint32_t)=dlsym(sky,"SLSSpaceSetTransform");
            if (!connection || !create || !destroy || !get || !set) {
                NSLog(@"[MonitorFitDockProbe] Required symbols unavailable; nothing changed.");
                return;
            }
            int cid=connection();
            // Even flags request a managed Space. Ordinary apps cannot create it.
            // It is empty, never shown, never assigned to a display, and destroyed
            // in this synchronous block. No user Space ID is queried or modified.
            uint64_t sid=create(cid,0,NULL);
            if (!sid) {
                NSLog(@"[MonitorFitDockProbe] Managed-Space creation denied; nothing changed.");
                return;
            }
            @try {
                uint32_t flags=0;
                CGAffineTransform original=get(cid,sid,&flags);
                CGAffineTransform requested=CGAffineTransformMakeScale(1.1,1.1);
                set(cid,sid,requested,flags);
                uint32_t readFlags=0;
                CGAffineTransform actual=get(cid,sid,&readFlags);
                BOOL accepted=isfinite(actual.a) && isfinite(actual.b) && isfinite(actual.c) &&
                    isfinite(actual.d) && isfinite(actual.tx) && isfinite(actual.ty) &&
                    fabs(actual.a-requested.a)<.0001 && fabs(actual.d-requested.d)<.0001 &&
                    fabs(actual.b)<.0001 && fabs(actual.c)<.0001 &&
                    fabs(actual.tx)<.0001 && fabs(actual.ty)<.0001;
                set(cid,sid,original,flags);
                NSLog(@"[MonitorFitDockProbe] Empty managed Space transform %@; readback=(%g,%g), flags=%u. No desktop preview performed.",accepted?@"ACCEPTED":@"REFUSED",actual.a,actual.d,readFlags);
            } @finally {
                destroy(cid,sid);
                NSLog(@"[MonitorFitDockProbe] Temporary unshown Space destroyed.");
            }
        });
    }
}
