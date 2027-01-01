// Standalone Cocoa window for the bundled UI. Never pass the session URL on the command line.
#import <Cocoa/Cocoa.h>
#import <WebKit/WebKit.h>

@interface TGFWindow : NSObject <NSApplicationDelegate, WKNavigationDelegate, WKUIDelegate, WKScriptMessageHandler>
@property(nonatomic,strong) NSWindow *window;
@property(nonatomic,strong) WKWebView *view;
@property(nonatomic,strong) NSURL *start;
@property(nonatomic,assign) BOOL checking;
@property(nonatomic,assign) BOOL ready;
@property(nonatomic,assign) int result;
@end

@implementation TGFWindow
- (void)finish:(int)code {
    self.result = code;
    if (self.checking) {
        // A WebKit delegate is not an AppKit event. stop: alone can wait for
        // another user event forever on a non-interactive runner.
        fflush(stdout);
        exit(code);
    }
    [NSApp stop:nil];
    [NSApp postEvent:[NSEvent otherEventWithType:NSEventTypeApplicationDefined location:NSZeroPoint
        modifierFlags:0 timestamp:0 windowNumber:0 context:nil subtype:0 data1:0 data2:0] atStart:NO];
}
- (BOOL)local:(NSURL *)url {
    return [url.scheme isEqualToString:@"http"] && [url.host isEqualToString:@"127.0.0.1"] &&
        [url.port isEqual:self.start.port] && [url.path isEqualToString:@"/"] &&
        !url.user && !url.password && !url.query;
}
- (void)webView:(WKWebView *)webView decidePolicyForNavigationAction:(WKNavigationAction *)action
        decisionHandler:(void (^)(WKNavigationActionPolicy))handler {
    BOOL allowed = action.targetFrame.isMainFrame && [self local:action.request.URL];
    handler(allowed ? WKNavigationActionPolicyAllow : WKNavigationActionPolicyCancel);
}
- (void)webViewWebContentProcessDidTerminate:(WKWebView *)webView {
    [self finish:2];
}
- (void)webView:(WKWebView *)webView didFailProvisionalNavigation:(WKNavigation *)navigation withError:(NSError *)error {
    fprintf(stderr, "TGF local view navigation failed (%ld).\n", (long)error.code);
    if (self.checking) [self finish:6];
}
- (void)webView:(WKWebView *)webView didFinishNavigation:(WKNavigation *)navigation {
    if (self.checking) fputs("TGF: local document loaded.\n", stderr);
}
- (void)webView:(WKWebView *)webView runOpenPanelWithParameters:(WKOpenPanelParameters *)parameters
        initiatedByFrame:(WKFrameInfo *)frame completionHandler:(void (^)(NSArray<NSURL *> *))completion {
    if (!frame.isMainFrame || ![self local:webView.URL] || self.checking) { completion(nil); return; }
    NSOpenPanel *panel = [NSOpenPanel openPanel];
    panel.allowsMultipleSelection = parameters.allowsMultipleSelection;
    panel.canChooseDirectories = NO;
    panel.canChooseFiles = YES;
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        completion(response == NSModalResponseOK ? panel.URLs : nil);
    }];
}
- (void)userContentController:(WKUserContentController *)controller didReceiveScriptMessage:(WKScriptMessage *)message {
    if (!message.frameInfo.isMainFrame || ![self local:self.view.URL] || ![message.body isKindOfClass:NSString.class]) return;
    if ([message.name isEqualToString:@"tgfReady"] && [message.body isEqualToString:@"ready"]) {
        self.ready = YES;
        self.result = 0;
        if (self.checking) {
            puts("TGF_WINDOW_OK WKWebView");
            [self finish:0];
        } else {
            puts("TGF_WINDOW_READY");
            fflush(stdout);
        }
        return;
    }
    if (!self.ready || self.checking || ![message.name isEqualToString:@"tgfSave"]) return;
    NSString *text = message.body;
    NSRange split = [text rangeOfString:@"\n"];
    if (split.location == NSNotFound || [text lengthOfBytesUsingEncoding:NSUTF8StringEncoding] > 16*1024*1024) return;
    NSString *kind = [text substringToIndex:split.location];
    if (![[NSPredicate predicateWithFormat:@"SELF MATCHES %@", @"[A-Za-z0-9_-]{1,48}"] evaluateWithObject:kind]) return;
    NSData *data = [[text substringFromIndex:NSMaxRange(split)] dataUsingEncoding:NSUTF8StringEncoding];
    if (![NSJSONSerialization JSONObjectWithData:data options:0 error:nil]) return;
    NSSavePanel *panel = [NSSavePanel savePanel];
    panel.nameFieldStringValue = [NSString stringWithFormat:@"TGF5-%@.json", kind];
    [panel beginSheetModalForWindow:self.window completionHandler:^(NSModalResponse response) {
        if (response != NSModalResponseOK) return;
        BOOL ok = [panel.URL.pathExtension.lowercaseString isEqualToString:@"json"] &&
            [data writeToURL:panel.URL options:NSDataWritingAtomic error:nil];
        [self.view evaluateJavaScript:ok ? @"window.tgfSaved(true)" : @"window.tgfSaved(false)" completionHandler:nil];
    }];
}
- (void)applicationDidFinishLaunching:(NSNotification *)notification {
    if (self.checking) fputs("TGF: Cocoa started.\n", stderr);
    WKWebViewConfiguration *config = [WKWebViewConfiguration new];
    config.websiteDataStore = [WKWebsiteDataStore nonPersistentDataStore];
    [config.userContentController addScriptMessageHandler:self name:@"tgfReady"];
    [config.userContentController addScriptMessageHandler:self name:@"tgfSave"];
    self.view = [[WKWebView alloc] initWithFrame:NSZeroRect configuration:config];
    self.view.navigationDelegate = self;
    self.view.UIDelegate = self;
    NSWindowStyleMask mask = NSWindowStyleMaskTitled | NSWindowStyleMaskClosable | NSWindowStyleMaskResizable | NSWindowStyleMaskMiniaturizable;
    self.window = [[NSWindow alloc] initWithContentRect:NSMakeRect(0,0,1140,780)
        styleMask:mask backing:NSBackingStoreBuffered defer:NO];
    self.window.title = @"TGF Tuning Pack 5.0.2";
    self.window.releasedWhenClosed = NO;
    self.window.contentView = self.view;
    [self.window center];
    [self.window makeKeyAndOrderFront:nil];
    [NSApp activateIgnoringOtherApps:YES];
    [self.view loadRequest:[NSURLRequest requestWithURL:self.start]];
    if (self.checking) {
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 80*NSEC_PER_SEC), dispatch_get_main_queue(), ^{
            if (!self.ready) { fputs("TGF: the local view did not initialize.\n", stderr); [self finish:7]; }
        });
    }
}
- (BOOL)applicationShouldTerminateAfterLastWindowClosed:(NSApplication *)sender { return YES; }
@end

int main(int argc, char **argv) {
    @autoreleasepool {
        char buffer[144];
        if (!fgets(buffer,sizeof(buffer),stdin)) return 3;
        NSString *address = [[NSString stringWithUTF8String:buffer] stringByTrimmingCharactersInSet:NSCharacterSet.newlineCharacterSet];
        if (![[NSPredicate predicateWithFormat:@"SELF MATCHES %@", @"http://127\\.0\\.0\\.1:[0-9]{1,5}/#[0-9a-f]{64}"] evaluateWithObject:address]) return 3;
        TGFWindow *delegate = [TGFWindow new];
        delegate.start = [NSURL URLWithString:address];
        delegate.checking = argc == 2 && !strcmp(argv[1],"--check");
        delegate.result = 1;
        [NSApplication sharedApplication];
        [NSApp setActivationPolicy:NSApplicationActivationPolicyRegular];
        NSApp.delegate = delegate;
        NSMenu *bar = [NSMenu new];
        NSMenuItem *app = [NSMenuItem new], *edit = [NSMenuItem new];
        [bar addItem:app]; [bar addItem:edit];
        NSMenu *menu = [[NSMenu alloc] initWithTitle:@"TGF"];
        [menu addItemWithTitle:@"Quit TGF" action:@selector(terminate:) keyEquivalent:@"q"];
        app.submenu = menu;
        NSMenu *editing = [[NSMenu alloc] initWithTitle:@"Edit"];
        [editing addItemWithTitle:@"Cut" action:@selector(cut:) keyEquivalent:@"x"];
        [editing addItemWithTitle:@"Copy" action:@selector(copy:) keyEquivalent:@"c"];
        [editing addItemWithTitle:@"Paste" action:@selector(paste:) keyEquivalent:@"v"];
        [editing addItemWithTitle:@"Select All" action:@selector(selectAll:) keyEquivalent:@"a"];
        edit.submenu = editing;
        NSApp.mainMenu = bar;
        [NSApp run];
        return delegate.result;
    }
}
