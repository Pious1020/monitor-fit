// Native compositor experiments. Each test restores or removes its own changes.
#import <AppKit/AppKit.h>
#import <dlfcn.h>

static int (*Connection)(void);
static CFArrayRef (*CopyDisplays)(int);
static CGAffineTransform (*GetTransform)(int, uint64_t, uint32_t *);
static void (*SetTransform)(int, uint64_t, CGAffineTransform, uint32_t);
static CGError (*GetZoom)(int, CGDirectDisplayID, CGPoint *, double *, bool *);
static CGError (*SetZoom)(int, CGDirectDisplayID, CGPoint *, double, uint32_t, uint32_t, double);
static void Load(void) {
    void *sky = dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight", RTLD_LAZY);
    Connection = dlsym(sky,"SLSMainConnectionID"); CopyDisplays = dlsym(sky,"SLSCopyManagedDisplaySpaces");
    GetTransform = dlsym(sky,"SLSSpaceGetTransform"); SetTransform = dlsym(sky,"SLSSpaceSetTransform");
    GetZoom = dlsym(sky,"SLSGetZoomParametersForDisplay"); SetZoom = dlsym(sky,"SLSSetZoomParametersForDisplay");
}
static void Log(NSString *text) {
    NSString *line = [text stringByAppendingString:@"\n"];
    NSFileHandle *file = [NSFileHandle fileHandleForWritingAtPath:@"/tmp/monitorfit-compositor-test.log"];
    if (!file) [line writeToFile:@"/tmp/monitorfit-compositor-test.log" atomically:YES encoding:NSUTF8StringEncoding error:NULL];
    else { [file seekToEndOfFile]; [file writeData:[line dataUsingEncoding:NSUTF8StringEncoding]]; [file closeFile]; }
}
static NSString *Describe(CGAffineTransform t) { return [NSString stringWithFormat:@"[%g %g %g %g %g %g]",t.a,t.b,t.c,t.d,t.tx,t.ty]; }

@interface CompositorTest : NSObject <NSApplicationDelegate>
@property NSWindow *window;
@property NSTextField *status;
@property uint64_t space;
@property uint32_t options;
@property CGAffineTransform original;
@property CGDirectDisplayID display;
@property CGRect bounds;
@property CGPoint zoomCenter;
@property double zoomScale;
@property bool zoomSmoothing;
@property int activeTest;
@property NSTask *guardian;
@property NSWindow *layerWindow;
@property NSWindow *widgetWindow;
@property uint64_t ownedSpace;
@property NSInteger nativeClicks;
@property id mouseObserver;
@end
@implementation CompositorTest
- (void)applicationDidFinishLaunching:(NSNotification *)note {
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,580,300) styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"Monitor Fit — Compositor Test"; self.window.releasedWhenClosed = NO;
    self.status = [NSTextField wrappingLabelWithString:@"Test a native desktop transform. The external display restores automatically after 15 seconds."];
    self.status.frame = NSMakeRect(24,200,532,70);
    [self.window.contentView addSubview:self.status];
    int i=0;
    for (NSString *title in @[@"Test Space transform",@"Test native zoom-out",@"Restore now"]) {
        NSButton *button = [NSButton buttonWithTitle:title target:self action:@selector(test:)];
        button.tag = ++i; button.frame=NSMakeRect(24+(i-1)*180,90,175,35);
        [self.window.contentView addSubview:button];
    }
    NSButton *owned=[NSButton buttonWithTitle:@"Check an empty app-owned Space" target:self action:@selector(checkOwnedSpace:)];
    owned.frame=NSMakeRect(24,40,270,32); [self.window.contentView addSubview:owned];
    NSButton *live=[NSButton buttonWithTitle:@"Test live native layer (45 seconds)" target:self action:@selector(testLiveLayer:)];
    live.frame=NSMakeRect(24,140,350,32); [self.window.contentView addSubview:live];
    NSButton *pointer=[NSButton buttonWithTitle:@"Test pointer on MacBook" target:self action:@selector(testLiveLayer:)];
    pointer.tag=1; pointer.frame=NSMakeRect(305,40,250,32); [self.window.contentView addSubview:pointer];
    NSScreen *builtIn = nil;
    for (NSScreen *screen in NSScreen.screens) if (CGDisplayIsBuiltin([screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue])) builtIn=screen;
    if (builtIn) [self.window setFrameOrigin:NSMakePoint(NSMidX(builtIn.visibleFrame)-290,NSMidY(builtIn.visibleFrame)-125)];
    else [self.window center];
    NSMenu *menu=[NSMenu new]; NSMenuItem *item=[NSMenuItem new]; NSMenu *submenu=[NSMenu new];
    [submenu addItemWithTitle:@"Quit" action:@selector(terminate:) keyEquivalent:@"q"]; item.submenu=submenu; [menu addItem:item]; NSApp.mainMenu=menu;
    [self.window makeKeyAndOrderFront:nil]; [NSApp activateIgnoringOtherApps:YES];
    // Observe delivery inside this test app only; never intercept or rewrite input.
    self.mouseObserver=[NSEvent addLocalMonitorForEventsMatchingMask:NSEventMaskLeftMouseDown handler:^NSEvent *(NSEvent *event) {
        Log([NSString stringWithFormat:@"App mouse delivery window=%@ location=%@ global=%@",event.window.title,NSStringFromPoint(event.locationInWindow),NSStringFromPoint(NSEvent.mouseLocation)]);
        return event;
    }];
}
- (void)testLiveLayer:(id)sender {
    if (self.activeTest || self.ownedSpace) return;
    NSScreen *external=nil;
    for (NSScreen *screen in NSScreen.screens)
        if ((BOOL)CGDisplayIsBuiltin([screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue]) == ([sender tag]==1)) { external=screen; break; }
    if (!external) return;
    void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY);
    uint64_t (*create)(int,uint32_t,CFDictionaryRef)=dlsym(sky,"SLSSpaceCreate");
    void (*add)(int,uint64_t,CFArrayRef,uint32_t)=dlsym(sky,"SLSSpaceAddWindowsAndRemoveFromSpaces");
    void (*show)(int,CFArrayRef)=dlsym(sky,"SLSShowSpaces");
    void (*level)(int,uint64_t,int)=dlsym(sky,"SLSSpaceSetAbsoluteLevel");
    if (!create || !add || !show || !level) { self.status.stringValue=@"Native layer symbols unavailable."; return; }
    self.ownedSpace=create(Connection(),1,NULL);
    if (!self.ownedSpace) return;
    self.nativeClicks=0;
    NSRect f=external.frame;
    self.layerWindow=[[NSWindow alloc] initWithContentRect:NSMakeRect(f.origin.x+400,NSMaxY(f)-450,600,320)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    self.layerWindow.title=@"Native layer — click target"; self.layerWindow.releasedWhenClosed=NO;
    self.layerWindow.backgroundColor=[NSColor colorWithRed:.10 green:.25 blue:.45 alpha:1];
    NSButton *target=[NSButton buttonWithTitle:@"Native click target: 0" target:self action:@selector(nativeClick:)];
    target.frame=NSMakeRect(180,120,240,60); [self.layerWindow.contentView addSubview:target];
    [self.layerWindow orderFront:nil];
    add(Connection(),self.ownedSpace,(__bridge CFArrayRef)@[@(self.layerWindow.windowNumber)],7);
    CGDirectDisplayID display=[external.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
    CGRect b=CGDisplayBounds(display); CGFloat scale=.7;
    CGAffineTransform targetTransform=CGAffineTransformMake(scale,0,0,scale,b.origin.x*(1-scale),b.origin.y*(1-scale));
    CGAffineTransform t=CGAffineTransformInvert(targetTransform);
    SetTransform(Connection(),self.ownedSpace,t,0);
    level(Connection(),self.ownedSpace,1);
    show(Connection(),(__bridge CFArrayRef)@[@(self.ownedSpace)]);
    self.widgetWindow=[[NSWindow alloc] initWithContentRect:NSMakeRect(f.origin.x+40,f.origin.y+80,260,120)
        styleMask:NSWindowStyleMaskTitled|NSWindowStyleMaskClosable backing:NSBackingStoreBuffered defer:NO];
    self.widgetWindow.title=@"Native widget control"; self.widgetWindow.releasedWhenClosed=NO;
    NSButton *widget=[NSButton buttonWithTitle:@"Independent widget target" target:self action:@selector(widgetClick:)];
    widget.frame=NSMakeRect(20,35,220,45); [self.widgetWindow.contentView addSubview:widget];
    [self.widgetWindow orderFront:nil];
    [self.layerWindow makeKeyAndOrderFront:nil];
    uint32_t flags=0; CGAffineTransform actual=GetTransform(Connection(),self.ownedSpace,&flags);
    self.status.stringValue=[NSString stringWithFormat:@"Live own-window layer %@ flags %u. Closes automatically in 45 seconds.",Describe(actual),flags];
    Log(self.status.stringValue);
    Log([NSString stringWithFormat:@"Layer source frame %@, button %@; widget frame %@",NSStringFromRect(self.layerWindow.frame),NSStringFromRect(target.frame),NSStringFromRect(self.widgetWindow.frame)]);
    [NSTimer scheduledTimerWithTimeInterval:45 repeats:NO block:^(NSTimer *timer) { [self restoreLiveLayer]; }];
}
- (void)nativeClick:(NSButton *)sender {
    self.nativeClicks++;
    sender.title=[NSString stringWithFormat:@"Native click target: %ld",(long)self.nativeClicks];
    Log([NSString stringWithFormat:@"Native layer button received click %ld.",(long)self.nativeClicks]);
}
- (void)widgetClick:(NSButton *)sender { sender.title=@"Widget click received"; Log(@"Independent widget received click."); }
- (void)restoreLiveLayer {
    if (!self.ownedSpace) return;
    [self.layerWindow close]; self.layerWindow=nil;
    [self.widgetWindow close]; self.widgetWindow=nil;
    void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY);
    void (*destroy)(int,uint64_t)=dlsym(sky,"SLSSpaceDestroy");
    destroy(Connection(),self.ownedSpace); self.ownedSpace=0;
    self.status.stringValue=@"Live native layer closed and its Space destroyed."; Log(self.status.stringValue);
}
- (void)checkOwnedSpace:(id)sender {
    void *sky=dlopen("/System/Library/PrivateFrameworks/SkyLight.framework/SkyLight",RTLD_LAZY);
    uint64_t (*create)(int,uint32_t,CFDictionaryRef)=dlsym(sky,"SLSSpaceCreate");
    void (*destroy)(int,uint64_t)=dlsym(sky,"SLSSpaceDestroy");
    int cid=Connection(); uint64_t sid=create(cid,1,NULL);
    if (!sid) { Log(@"Could not create positive-control Space."); return; }
    SetTransform(cid,sid,CGAffineTransformMakeScale(.9,.9),0);
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        uint32_t flags=0; CGAffineTransform t=GetTransform(cid,sid,&flags);
        self.status.stringValue=[NSString stringWithFormat:@"Empty app-owned Space transform: %@. Test object destroyed.",Describe(t)];
        Log(self.status.stringValue); destroy(cid,sid);
    });
}
- (void)test:(NSButton *)sender {
    if (sender.tag==3) { [self restore]; return; }
    if (self.activeTest || self.ownedSpace) return;
    int cid=Connection();
    for (NSScreen *screen in NSScreen.screens) {
        CGDirectDisplayID d=[screen.deviceDescription[@"NSScreenNumber"] unsignedIntValue];
        if (!CGDisplayIsBuiltin(d)) { self.display=d; self.bounds=CGDisplayBounds(d); break; }
    }
    if (!self.display) return;
    NSArray *displays=CFBridgingRelease(CopyDisplays(cid));
    CFUUIDRef uuid=CGDisplayCreateUUIDFromDisplayID(self.display);
    NSString *identifier=CFBridgingRelease(CFUUIDCreateString(NULL,uuid)); CFRelease(uuid);
    for (NSDictionary *d in displays) if ([d[@"Display Identifier"] isEqual:identifier]) self.space=[d[@"Current Space"][@"ManagedSpaceID"] unsignedLongLongValue];
    if (!self.space) { self.status.stringValue=@"External desktop Space not found."; return; }
    uint32_t options=0; self.original=GetTransform(cid,self.space,&options); self.options=options;
    CGPoint center; double scale; bool smoothing;
    if (GetZoom(cid,self.display,&center,&scale,&smoothing)) return;
    self.zoomCenter=center; self.zoomScale=scale; self.zoomSmoothing=smoothing;
    // Independent process restores even if this test app stops responding.
    self.guardian=[NSTask new]; self.guardian.executableURL=NSBundle.mainBundle.executableURL;
    self.guardian.arguments=@[@"--restore",@(self.space).stringValue,@(options).stringValue,
        @(self.original.a).stringValue,@(self.original.b).stringValue,@(self.original.c).stringValue,@(self.original.d).stringValue,@(self.original.tx).stringValue,@(self.original.ty).stringValue,
        @(self.display).stringValue,@(center.x).stringValue,@(center.y).stringValue,@(scale).stringValue,@(smoothing).stringValue];
    NSError *error=nil; if (![self.guardian launchAndReturnError:&error]) { self.status.stringValue=error.localizedDescription; return; }
    self.activeTest=(int)sender.tag;
    [NSTimer scheduledTimerWithTimeInterval:15 repeats:NO block:^(NSTimer *timer) { [self restore]; }];
    if (sender.tag==1) {
        CGFloat s=.9; CGRect b=self.bounds;
        CGAffineTransform t=CGAffineTransformMake(s,0,0,s,b.origin.x*(1-s)+b.size.width*(1-s)/2,b.origin.y*(1-s));
        Log([NSString stringWithFormat:@"Space %llu original %@ flags %u requested %@",self.space,Describe(self.original),options,Describe(t)]);
        SetTransform(cid,self.space,t,options);
    } else {
        CGPoint p=CGPointMake(CGRectGetMidX(self.bounds),CGRectGetMidY(self.bounds));
        CGError result=SetZoom(cid,self.display,&p,.9,smoothing,0,0);
        Log([NSString stringWithFormat:@"Zoom request .9 result=%d",result]);
    }
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW,NSEC_PER_SEC),dispatch_get_main_queue(),^{
        uint32_t readOptions=0; CGAffineTransform t=GetTransform(cid,self.space,&readOptions);
        CGPoint p; double s; bool smooth; CGError e=GetZoom(cid,self.display,&p,&s,&smooth);
        self.status.stringValue=[NSString stringWithFormat:@"Space %@ flags %u. Zoom %g at (%g,%g), error %d. Restoring automatically.",Describe(t),readOptions,s,p.x,p.y,e];
        Log(self.status.stringValue);
    });
}
- (void)restore {
    [self restoreLiveLayer];
    if (!self.activeTest) return;
    SetTransform(Connection(),self.space,self.original,self.options);
    CGPoint p=self.zoomCenter; SetZoom(Connection(),self.display,&p,self.zoomScale,self.zoomSmoothing,0,0);
    self.activeTest=0; self.status.stringValue=@"Original Space transform and zoom restored.";
    Log(self.status.stringValue);
}
- (void)applicationWillTerminate:(NSNotification *)notification {
    [self restore];
    if (self.mouseObserver) [NSEvent removeMonitor:self.mouseObserver];
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end
int main(int argc,const char **argv) { @autoreleasepool {
    Load();
    if (argc==15 && strcmp(argv[1],"--restore")==0) {
        [NSThread sleepForTimeInterval:18];
        CGAffineTransform t=CGAffineTransformMake(atof(argv[4]),atof(argv[5]),atof(argv[6]),atof(argv[7]),atof(argv[8]),atof(argv[9]));
        SetTransform(Connection(),strtoull(argv[2],NULL,10),t,(uint32_t)strtoul(argv[3],NULL,10));
        CGPoint p=CGPointMake(atof(argv[11]),atof(argv[12])); SetZoom(Connection(),(uint32_t)atoi(argv[10]),&p,atof(argv[13]),atoi(argv[14]),0,0);
        Log(@"Independent restoration completed."); return 0;
    }
    NSApplication *app=NSApplication.sharedApplication; app.activationPolicy=NSApplicationActivationPolicyRegular;
    CompositorTest *delegate=[CompositorTest new]; app.delegate=delegate; [app run];
} return 0; }
