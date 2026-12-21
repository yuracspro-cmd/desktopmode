#import <UIKit/UIKit.h>
#import "DMDesktopView.h"

// Управление с телефона: узкая ручка на левом краю экрана -> тачпад на весь экран,
// сверху кнопки Exit и Keyboard, снизу выдвигается клавиатура EN/RU/123.
@interface DMTouchpadController : NSObject

@property (nonatomic, weak) DMDesktopView *desktop;

+ (instancetype)shared;

// Показать ручку (когда подключён внешний экран)
- (void)show;
// Убрать всё (когда внешний экран отключён)
- (void)hide;
// Внешний экран отключён (на iPad ручка остаётся для режима "второй экран")
- (void)externalGone;

@end
