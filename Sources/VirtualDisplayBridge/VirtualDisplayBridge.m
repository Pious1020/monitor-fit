#import "VirtualDisplayBridge.h"

// Only the selectors used by this app are declared. Resolve classes dynamically
// so a missing private API produces a recoverable error rather than a launch crash.
@interface NSObject (MFVirtualDisplaySelectors)
- (instancetype)initWithWidth:(NSUInteger)width height:(NSUInteger)height refreshRate:(CGFloat)rate;
- (instancetype)initWithDescriptor:(id)descriptor;
- (BOOL)applySettings:(id)settings;
- (CGDirectDisplayID)displayID;
- (void)setQueue:(dispatch_queue_t)queue;
- (void)setName:(NSString *)name;
- (void)setMaxPixelsWide:(unsigned int)value;
- (void)setMaxPixelsHigh:(unsigned int)value;
- (void)setSizeInMillimeters:(CGSize)value;
- (void)setVendorID:(unsigned int)value;
- (void)setProductID:(unsigned int)value;
- (void)setSerialNum:(unsigned int)value;
- (void)setModes:(NSArray *)modes;
- (void)setHiDPI:(unsigned int)value;
@end

@implementation MFVirtualDisplay {
    id _display;
}
+ (instancetype)createWithWidth:(NSUInteger)width height:(NSUInteger)height error:(NSError **)error {
    @try {
        Class descriptorClass = NSClassFromString(@"CGVirtualDisplayDescriptor");
        Class displayClass = NSClassFromString(@"CGVirtualDisplay");
        Class modeClass = NSClassFromString(@"CGVirtualDisplayMode");
        Class settingsClass = NSClassFromString(@"CGVirtualDisplaySettings");
        if (!descriptorClass || !displayClass || !modeClass || !settingsClass) {
            @throw [NSException exceptionWithName:@"Unavailable" reason:@"This macOS version does not expose the virtual-display API." userInfo:nil];
        }
        id descriptor = [descriptorClass new];
        [descriptor setQueue:dispatch_get_main_queue()];
        [descriptor setName:@"Monitor Fit Desktop"];
        [descriptor setMaxPixelsWide:(unsigned int)width];
        [descriptor setMaxPixelsHigh:(unsigned int)height];
        [descriptor setSizeInMillimeters:CGSizeMake(width * 0.2646, height * 0.2646)];
        [descriptor setVendorID:0x4D46];
        [descriptor setProductID:0x0001];
        [descriptor setSerialNum:0x4D460001];
        id display = [[displayClass alloc] initWithDescriptor:descriptor];
        id mode = [[modeClass alloc] initWithWidth:width height:height refreshRate:60];
        id settings = [settingsClass new];
        [settings setHiDPI:0];
        [settings setModes:@[mode]];
        if (!display || ![display applySettings:settings] || ![display displayID]) {
            @throw [NSException exceptionWithName:@"CreationFailed" reason:@"macOS could not create the smaller desktop. Stop any other virtual-display apps and try again." userInfo:nil];
        }
        MFVirtualDisplay *owner = [MFVirtualDisplay new];
        owner->_display = display;
        return owner;
    } @catch (NSException *exception) {
        if (error) *error = [NSError errorWithDomain:@"MonitorFit.VirtualDisplay" code:1 userInfo:@{NSLocalizedDescriptionKey: exception.reason ?: @"Virtual display failed."}];
        return nil;
    }
}
- (CGDirectDisplayID)displayID { return [_display displayID]; }
@end
