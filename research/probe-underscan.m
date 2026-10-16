// Read-only MonitorPanel probe; no display changes.
#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>
#import <objc/message.h>

int main(void) { @autoreleasepool {
    [[NSBundle bundleWithPath:@"/System/Library/PrivateFrameworks/MonitorPanel.framework"] load];
    Class cls = NSClassFromString(@"MPDisplay");
    if (!cls) { puts("MonitorPanel MPDisplay unavailable"); return 1; }
    CGDirectDisplayID displays[16]; uint32_t count = 0;
    CGGetOnlineDisplayList(16, displays, &count);
    for (uint32_t i=0; i<count; i++) {
        if (CGDisplayIsBuiltin(displays[i])) continue;
        id object = ((id (*)(id, SEL, uint32_t))objc_msgSend)([cls alloc], NSSelectorFromString(@"initWithCGSDisplayID:"), displays[i]);
        printf("Display %u\n", displays[i]);
        for (NSString *name in @[@"supportsUnderscan", @"underscan", @"minUnderscan", @"maxUnderscan"]) {
            SEL selector = NSSelectorFromString(name);
            if ([object respondsToSelector:selector]) printf("  %s = %d\n", name.UTF8String, ((int (*)(id, SEL))objc_msgSend)(object, selector));
        }
    }
} }
