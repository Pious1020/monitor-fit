#import "NativeDisplayBridge.h"
#import <objc/message.h>
#import <math.h>

@interface MFNativeDisplayControl ()
@property(nonatomic, readwrite) CGDirectDisplayID displayID;
@property(nonatomic, readwrite) double minimumScale;
@property(nonatomic, readwrite) double maximumScale;
@property(nonatomic, readwrite) double originalScale;
@property(nonatomic, readwrite) double currentScale;
@end

@implementation MFNativeDisplayControl
static void Fail(NSError **error, NSString *message) {
    if (error) *error = [NSError errorWithDomain:@"dev.piousvir.monitorfit.native" code:1 userInfo:@{NSLocalizedDescriptionKey:message}];
}
static id GetDisplay(CGDirectDisplayID displayID) {
    static dispatch_once_t once;
    dispatch_once(&once, ^{ [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/MonitorPanel.framework"] load]; });
    Class cls = NSClassFromString(@"MPDisplay");
    SEL initializer = NSSelectorFromString(@"initWithCGSDisplayID:");
    if (!cls || ![cls instancesRespondToSelector:initializer]) return nil;
    id object = ((id (*)(id, SEL, int))objc_msgSend)([cls alloc], initializer, (int)displayID);
    for (NSString *name in @[@"supportsUnderscan", @"underscan", @"minUnderscan", @"maxUnderscan", @"setUnderscan:"]) {
        if (![object respondsToSelector:NSSelectorFromString(name)]) return nil;
    }
    return object;
}
static int Read(id object, NSString *name) { return ((int (*)(id, SEL))objc_msgSend)(object, NSSelectorFromString(name)); }
- (nullable instancetype)initWithDisplayID:(CGDirectDisplayID)displayID error:(NSError **)error {
    self = [super init];
    if (!self) return nil;
    if (CGDisplayIsBuiltin(displayID) || !CGDisplayIsOnline(displayID)) { Fail(error, @"Connect an external monitor to use native sizing."); return nil; }
    @try {
        id object = GetDisplay(displayID);
        if (!object || !((BOOL (*)(id, SEL))objc_msgSend)(object, NSSelectorFromString(@"supportsUnderscan"))) {
            Fail(error, @"This monitor does not report native underscan support."); return nil;
        }
        _displayID = displayID;
        _minimumScale = Read(object, @"minUnderscan")/10000.0;
        _maximumScale = Read(object, @"maxUnderscan")/10000.0;
        _originalScale = _currentScale = Read(object, @"underscan")/10000.0;
        if (_minimumScale <= 0 || _maximumScale > 1 || _minimumScale >= _maximumScale || _currentScale < _minimumScale || _currentScale > _maximumScale) {
            Fail(error, @"The monitor returned an unsupported native sizing range."); return nil;
        }
    } @catch (NSException *exception) { Fail(error, @"The native display interface is unavailable on this macOS version."); return nil; }
    return self;
}
- (BOOL)setScale:(double)scale error:(NSError **)error {
    if (!isfinite(scale) || scale < _minimumScale || scale > _maximumScale) { Fail(error, @"Choose a picture size within the monitor’s supported range."); return NO; }
    if (!CGDisplayIsOnline(_displayID)) { Fail(error, @"The external monitor disconnected."); return NO; }
    @try {
        id object = GetDisplay(_displayID);
        if (!object) { Fail(error, @"The native display interface is unavailable."); return NO; }
        int requested = (int)lround(scale*10000);
        ((void (*)(id, SEL, int))objc_msgSend)(object, NSSelectorFromString(@"setUnderscan:"), requested);
        id updated = GetDisplay(_displayID);
        if (!updated) { Fail(error, @"The system could not confirm the new picture size."); return NO; }
        _currentScale = Read(updated, @"underscan")/10000.0;
        if (fabs(_currentScale-scale) > 0.0002) { Fail(error, @"The system did not accept this picture size."); return NO; }
    } @catch (NSException *exception) { Fail(error, @"The native display sizing operation failed."); return NO; }
    return YES;
}
- (BOOL)restoreWithError:(NSError **)error { return [self setScale:_originalScale error:error]; }
@end
