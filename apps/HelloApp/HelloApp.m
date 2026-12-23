#import <UIKit/UIKit.h>

// Пример приложения для DesktopMode. Содержимое окна — обычный UIView.
// Клик курсора рабочий стол передаёт через dm_clickAtPoint:count:
// (протокол DMPointerTarget), поэтому UIButton здесь не нужен.
@interface HelloAppView : UIView
@end

@implementation HelloAppView {
    UILabel *_label;
    NSInteger _clicks;
}

- (instancetype)initWithFrame:(CGRect)f {
    if ((self = [super initWithFrame:f])) {
        self.backgroundColor = [UIColor colorWithWhite:0.97 alpha:1];
        self.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;

        _label = [[UILabel alloc] initWithFrame:self.bounds];
        _label.autoresizingMask = UIViewAutoresizingFlexibleWidth | UIViewAutoresizingFlexibleHeight;
        _label.textAlignment = NSTextAlignmentCenter;
        _label.numberOfLines = 0;
        _label.font = [UIFont systemFontOfSize:20];
        _label.textColor = [UIColor colorWithWhite:0.15 alpha:1];
        [self addSubview:_label];
        [self refresh];
    }
    return self;
}

- (void)refresh {
    _label.text = [NSString stringWithFormat:@"Hello from a .dmapp package\n\nClicks: %ld\n(click anywhere)", (long)_clicks];
}

- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count {
    _clicks++;
    [self refresh];
}

- (void)dm_appWillClose {
    NSLog(@"HelloApp: window closing after %ld clicks", (long)_clicks);
}

@end
