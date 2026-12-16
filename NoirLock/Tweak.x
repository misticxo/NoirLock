#import <UIKit/UIKit.h>
#import <objc/runtime.h>

// ---------- tiny logger so we can see what is happening on your iPad ----------
static NSString *const kLogPath = @"/var/mobile/Documents/NoirLock_log.txt";

static void NLLog(NSString *msg) {
    NSString *line = [msg stringByAppendingString:@"\n"];
    NSFileHandle *fh = [NSFileHandle fileHandleForWritingAtPath:kLogPath];
    if (!fh) {
        [line writeToFile:kLogPath atomically:YES encoding:NSUTF8StringEncoding error:nil];
        return;
    }
    [fh seekToEndOfFile];
    [fh writeData:[line dataUsingEncoding:NSUTF8StringEncoding]];
    [fh closeFile];
}

static void NLDumpView(UIView *v, int depth, NSMutableString *out) {
    [out appendFormat:@"%*s%@ frame=%@\n", depth * 2, "",
        NSStringFromClass([v class]), NSStringFromCGRect(v.frame)];
    for (UIView *s in v.subviews) NLDumpView(s, depth + 1, out);
}

// ---------- the Lock Screen now-playing view (iOS 16) ----------
@interface MRUNowPlayingView : UIView
@end

%hook MRUNowPlayingView

- (void)layoutSubviews {
    %orig;

    UIView *view = (UIView *)self;

    // PROOF IT WORKS: dark glass card with rounded corners and a thin border.
    view.backgroundColor = [UIColor colorWithWhite:0.0 alpha:0.85];
    view.layer.cornerRadius = 28.0;
    view.layer.borderWidth = 1.0;
    view.layer.borderColor = [UIColor colorWithWhite:1.0 alpha:0.15].CGColor;
    view.clipsToBounds = YES;

    // Write the view layout to the log ONE time so we can design around it.
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSMutableString *out = [NSMutableString stringWithString:@"--- MRUNowPlayingView hierarchy ---\n"];
        NLDumpView(view, 0, out);
        NLLog(out);
    });
}

%end

// ---------- runs when SpringBoard loads the tweak ----------
%ctor {
    NLLog(@"NoirLock loaded into SpringBoard");

    // 20 seconds later, list every class that looks like a music/media view,
    // in case the class name above is wrong on your iOS version.
    dispatch_after(dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_SEC),
                   dispatch_get_main_queue(), ^{
        unsigned int count = 0;
        Class *classes = objc_copyClassList(&count);
        NSMutableString *out = [NSMutableString stringWithString:@"--- classes with NowPlaying/MediaControls in name ---\n"];
        for (unsigned int i = 0; i < count; i++) {
            NSString *name = NSStringFromClass(classes[i]);
            if ([name containsString:@"NowPlaying"] || [name containsString:@"MediaControls"]) {
                [out appendFormat:@"%@\n", name];
            }
        }
        free(classes);
        NLLog(out);
    });
}
