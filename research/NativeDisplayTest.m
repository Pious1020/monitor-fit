// A small native underscan experiment. No capture, virtual displays, input taps,
// window moving, or administrator privileges. MonitorPanel is a private API.
#import <AppKit/AppKit.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>

static id DisplayObject(CGDirectDisplayID displayID) {
    Class cls = NSClassFromString(@"MPDisplay");
    SEL initializer = NSSelectorFromString(@"initWithCGSDisplayID:");
    if (!cls || ![cls instancesRespondToSelector:initializer]) return nil;
    return ((id (*)(id, SEL, int))objc_msgSend)([cls alloc], initializer, (int)displayID);
}
static int ReadInteger(id object, NSString *name) {
    return ((int (*)(id, SEL))objc_msgSend)(object, NSSelectorFromString(name));
}
static void WriteUnderscan(id object, int value) {
    ((void (*)(id, SEL, int))objc_msgSend)(object, NSSelectorFromString(@"setUnderscan:"), value);
}

@interface NativeDisplayTest : NSObject <NSApplicationDelegate>
@property NSWindow *window;
@property NSTextField *status;
@property NSTextField *selection;
@property NSSlider *slider;
@property NSButton *previewButton;
@property NSButton *restoreButton;
@property CGDirectDisplayID displayID;
@property int originalValue;
@property int minimumValue;
@property int maximumValue;
@property BOOL testing;
@property BOOL available;
@property NSDate *restoreAt;
@property NSTimer *timer;
@property NSString *displayName;
@end

@implementation NativeDisplayTest
- (NSTextField *)label:(NSString *)text size:(CGFloat)size weight:(NSFontWeight)weight {
    NSTextField *label = [NSTextField wrappingLabelWithString:text];
    label.font = [NSFont systemFontOfSize:size weight:weight];
    label.translatesAutoresizingMaskIntoConstraints = NO;
    return label;
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/MonitorPanel.framework"] load];
    for (NSScreen *screen in NSScreen.screens) {
        CGDirectDisplayID candidate = [screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
        if (CGDisplayIsBuiltin(candidate)) continue;
        id object = DisplayObject(candidate);
        BOOL valid = object != nil;
        for (NSString *selector in @[@"supportsUnderscan", @"underscan", @"minUnderscan", @"maxUnderscan", @"setUnderscan:"]) {
            if (![object respondsToSelector:NSSelectorFromString(selector)]) valid = NO;
        }
        if (!valid || !((BOOL (*)(id, SEL))objc_msgSend)(object, NSSelectorFromString(@"supportsUnderscan"))) continue;
        self.displayID = candidate; self.displayName = screen.localizedName;
        self.originalValue = ReadInteger(object, @"underscan");
        self.minimumValue = ReadInteger(object, @"minUnderscan");
        self.maximumValue = ReadInteger(object, @"maxUnderscan");
        self.available = self.minimumValue < self.maximumValue && self.originalValue >= self.minimumValue && self.originalValue <= self.maximumValue;
        if (self.available) break;
    }

    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0, 0, 520, 400)
        styleMask:NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskMiniaturizable
        backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"Monitor Fit — Native Display Test";
    self.window.releasedWhenClosed = NO;
    NSView *content = self.window.contentView;
    NSTextField *heading = [self label:@"Resize the whole picture." size:24 weight:NSFontWeightSemibold];
    NSTextField *description = [self label:@"This tests the monitor’s native underscan control. Your apps and mouse stay on the real desktop." size:13 weight:NSFontWeightRegular];
    description.textColor = NSColor.secondaryLabelColor;
    NSTextField *monitor = [self label:self.available ? [NSString stringWithFormat:@"%@ · native display control", self.displayName] : @"No external display reports native underscan support." size:12 weight:NSFontWeightMedium];
    monitor.textColor = NSColor.secondaryLabelColor;
    self.selection = [self label:@"" size:17 weight:NSFontWeightMedium];
    self.slider = [NSSlider sliderWithValue:self.available ? MAX(self.minimumValue, MIN(self.maximumValue, 9000)) : 90 minValue:self.available ? self.minimumValue : 75 maxValue:self.available ? self.maximumValue : 100 target:self action:@selector(selectionChanged:)];
    self.slider.translatesAutoresizingMaskIntoConstraints = NO;
    self.slider.enabled = self.available;
    self.slider.accessibilityLabel = @"Native picture size";
    self.status = [self label:self.available ? @"Ready. A preview restores your original picture size after 20 seconds." : @"This test cannot run on the connected displays." size:13 weight:NSFontWeightRegular];
    self.status.accessibilityIdentifier = @"nativeTestStatus";
    self.previewButton = [NSButton buttonWithTitle:@"Preview for 20 seconds" target:self action:@selector(preview:)];
    self.previewButton.bezelStyle = NSBezelStyleRounded;
    self.previewButton.enabled = self.available;
    self.restoreButton = [NSButton buttonWithTitle:@"Restore now" target:self action:@selector(restore:)];
    self.restoreButton.bezelStyle = NSBezelStyleRounded;
    self.restoreButton.enabled = NO;
    NSStackView *buttons = [NSStackView stackViewWithViews:@[self.previewButton, self.restoreButton]];
    buttons.orientation = NSUserInterfaceLayoutOrientationHorizontal;
    buttons.spacing = 12;
    NSTextField *footnote = [self label:@"This experiment only changes picture size. Position and widgets are not part of this test. Closing the app restores the original size." size:11 weight:NSFontWeightRegular];
    footnote.textColor = NSColor.secondaryLabelColor;
    NSStackView *stack = [NSStackView stackViewWithViews:@[monitor, heading, description, self.selection, self.slider, self.status, buttons, footnote]];
    stack.orientation = NSUserInterfaceLayoutOrientationVertical;
    stack.alignment = NSLayoutAttributeLeading;
    stack.spacing = 16;
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [content addSubview:stack];
    [NSLayoutConstraint activateConstraints:@[
        [stack.leadingAnchor constraintEqualToAnchor:content.leadingAnchor constant:28],
        [stack.trailingAnchor constraintEqualToAnchor:content.trailingAnchor constant:-28],
        [stack.topAnchor constraintEqualToAnchor:content.topAnchor constant:24],
        [self.slider.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [description.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [self.status.widthAnchor constraintEqualToAnchor:stack.widthAnchor],
        [footnote.widthAnchor constraintEqualToAnchor:stack.widthAnchor]
    ]];
    [self selectionChanged:nil];
    // Keep the test controls on the built-in display while the external changes.
    NSScreen *builtIn = nil;
    for (NSScreen *screen in NSScreen.screens) {
        if (CGDisplayIsBuiltin([screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue])) { builtIn = screen; break; }
    }
    if (builtIn) [self.window setFrameOrigin:NSMakePoint(NSMidX(builtIn.visibleFrame)-260, NSMidY(builtIn.visibleFrame)-200)];
    else [self.window center];
    NSMenu *menu = [NSMenu new];
    NSMenuItem *appItem = [NSMenuItem new];
    NSMenu *appMenu = [NSMenu new];
    [appMenu addItemWithTitle:@"Quit Native Display Test" action:@selector(terminate:) keyEquivalent:@"q"];
    appItem.submenu = appMenu;
    [menu addItem:appItem];
    NSApp.mainMenu = menu;
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
}
- (void)selectionChanged:(id)sender {
    self.selection.stringValue = [NSString stringWithFormat:@"Picture size: %.0f%%", round(self.slider.doubleValue/100.0)];
}
- (void)preview:(id)sender {
    if (!self.available || self.testing || CGDisplayIsOnline(self.displayID) == 0) return;
    int value = MAX(self.minimumValue, MIN(self.maximumValue, (int)lround(self.slider.doubleValue/100.0)*100));
    self.testing = YES;
    self.previewButton.enabled = NO; self.restoreButton.enabled = YES; self.slider.enabled = NO;
    self.restoreAt = [NSDate dateWithTimeIntervalSinceNow:20];
    // Arm restoration before entering the private API.
    self.timer = [NSTimer scheduledTimerWithTimeInterval:1 target:self selector:@selector(tick:) userInfo:nil repeats:YES];
    @try {
        WriteUnderscan(DisplayObject(self.displayID), value);
        int readback = ReadInteger(DisplayObject(self.displayID), @"underscan");
        NSLog(@"Native underscan: original=%d requested=%d readback=%d", self.originalValue, value, readback);
        self.status.stringValue = [NSString stringWithFormat:@"Requested %.0f%% · system reads %.0f%%. Restoring in 20 seconds.", value/100.0, readback/100.0];
    } @catch (NSException *exception) {
        [self restore:nil];
        self.status.stringValue = [NSString stringWithFormat:@"The native display control failed: %@", exception.reason];
    }
}
- (void)tick:(NSTimer *)timer {
    int remaining = MAX(0, (int)ceil(self.restoreAt.timeIntervalSinceNow));
    if (remaining == 0) { [self restore:nil]; return; }
    self.status.stringValue = [NSString stringWithFormat:@"Native picture-size preview · original size returns in %d seconds.", remaining];
}
- (void)restore:(id)sender {
    [self.timer invalidate]; self.timer = nil;
    if (!self.testing) return;
    @try {
        if (CGDisplayIsOnline(self.displayID)) {
            WriteUnderscan(DisplayObject(self.displayID), self.originalValue);
            int readback = ReadInteger(DisplayObject(self.displayID), @"underscan");
            NSLog(@"Native underscan restore: original=%d readback=%d", self.originalValue, readback);
            self.status.stringValue = readback == self.originalValue ? @"Original picture size restored. You can preview another size." : @"The system did not confirm restoration. Restore the display size in BetterDisplay.";
        } else self.status.stringValue = @"The external monitor disconnected.";
    } @catch (NSException *exception) {
        self.status.stringValue = @"Restoration failed. Restore the native underscan setting in BetterDisplay.";
    }
    self.testing = NO;
    self.previewButton.enabled = self.available; self.restoreButton.enabled = NO; self.slider.enabled = self.available;
}
- (void)applicationWillTerminate:(NSNotification *)notification { [self restore:nil]; }
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end

int main(int argc, const char *argv[]) { @autoreleasepool {
    NSApplication *app = [NSApplication sharedApplication];
    app.activationPolicy = NSApplicationActivationPolicyRegular;
    NativeDisplayTest *delegate = [NativeDisplayTest new];
    app.delegate = delegate;
    [app run];
} return 0; }
