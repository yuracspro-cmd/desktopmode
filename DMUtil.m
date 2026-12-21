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
