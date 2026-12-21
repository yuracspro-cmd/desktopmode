#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

BOOL DMIsPad(void);
// systemFontOfSize:weight: есть только с iOS 8.2: на старых системах берём обычный/жирный шрифт
UIFont *DMFont(CGFloat size, CGFloat weight);
// NSTimer с блоком (системный вариант есть только с iOS 10)
NSTimer *DMTimer(NSTimeInterval interval, BOOL repeats, void (^block)(NSTimer *t));

#ifdef __cplusplus
}
#endif

// Контроллер для наших окон: на iPad поворачивается вместе с устройством
@interface DMRotatingVC : UIViewController
@property (nonatomic, copy) void (^onLayout)(void);
@end

// Окно, пропускающее касания мимо своих вью (для ручки у левого края)
@interface DMPassWindow : UIWindow
@end
