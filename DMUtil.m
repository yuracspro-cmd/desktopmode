#import "DMUtil.h"

BOOL DMIsPad(void) {
    return [UIDevice currentDevice].userInterfaceIdiom == UIUserInterfaceIdiomPad;
}

UIFont *DMFont(CGFloat size, CGFloat weight) {
    if ([UIFont respondsToSelector:@selector(systemFontOfSize:weight:)]) {
        return [UIFont systemFontOfSize:size weight:weight];
    }
    return (weight >= 0.3) ? [UIFont boldSystemFontOfSize:size] : [UIFont systemFontOfSize:size];
}

@interface DMTimerTarget : NSObject
@property (nonatomic, copy) void (^block)(NSTimer *t);
- (void)fire:(NSTimer *)t;
@end

@implementation DMTimerTarget
- (void)fire:(NSTimer *)t {
    if (self.block) self.block(t);
}
@end

NSTimer *DMTimer(NSTimeInterval interval, BOOL repeats, void (^block)(NSTimer *t)) {
    DMTimerTarget *tg = [[DMTimerTarget alloc] init];
    tg.block = block;
    return [NSTimer scheduledTimerWithTimeInterval:interval target:tg
                                          selector:@selector(fire:) userInfo:nil repeats:repeats];
}

@implementation DMRotatingVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.view.backgroundColor = [UIColor clearColor];
}

- (BOOL)shouldAutorotate {
    return DMIsPad();
}

- (UIInterfaceOrientationMask)supportedInterfaceOrientations {
    return DMIsPad() ? UIInterfaceOrientationMaskAll : UIInterfaceOrientationMaskPortrait;
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    if (self.onLayout) self.onLayout();
}

@end

@implementation DMPassWindow

- (UIView *)hitTest:(CGPoint)p withEvent:(UIEvent *)e {
    UIView *v = [super hitTest:p withEvent:e];
    if (v == self || v == self.rootViewController.view) return nil;
    return v;
}

@end


NSString *DMTweakVersion(void) {
    static NSString *cached;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        NSString *status = [NSString stringWithContentsOfFile:@"/var/lib/dpkg/status" encoding:NSUTF8StringEncoding error:nil];
        NSRange r = [status rangeOfString:@"Package: ai.local.desktopmode\n"];
        if (r.location != NSNotFound) {
            NSString *rest = [status substringFromIndex:r.location];
            NSRange end = [rest rangeOfString:@"\n\n"];
            if (end.location != NSNotFound) rest = [rest substringToIndex:end.location];
            for (NSString *line in [rest componentsSeparatedByString:@"\n"]) {
                if ([line hasPrefix:@"Version: "]) {
                    cached = [[line substringFromIndex:9] stringByTrimmingCharactersInSet:[NSCharacterSet whitespaceCharacterSet]];
                    break;
                }
            }
        }
        if (cached.length == 0) cached = @"unknown";
    });
    return cached;
}

static NSArray<NSNumber *> *DMVersionParts(NSString *v) {
    NSRange cut = [v rangeOfCharacterFromSet:[NSCharacterSet characterSetWithCharactersInString:@"-+~"]];
    if (cut.location != NSNotFound) v = [v substringToIndex:cut.location];
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *p in [v componentsSeparatedByString:@"."]) [parts addObject:@([p integerValue])];
    return parts;
}

NSInteger DMVersionCompare(NSString *a, NSString *b) {
    NSArray<NSNumber *> *pa = DMVersionParts(a ?: @""), *pb = DMVersionParts(b ?: @"");
    NSUInteger n = MAX(pa.count, pb.count);
    for (NSUInteger i = 0; i < n; i++) {
        NSInteger x = i < pa.count ? pa[i].integerValue : 0;
        NSInteger y = i < pb.count ? pb[i].integerValue : 0;
        if (x < y) return -1;
        if (x > y) return 1;
    }
    return 0;
}

NSString *DMDataDirectory(void) {
    static NSString *dir = @"/var/mobile/Library/DesktopMode";
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    });
    return dir;
}
