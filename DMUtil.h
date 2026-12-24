#import <UIKit/UIKit.h>

#ifdef __cplusplus
extern "C" {
#endif

BOOL DMIsPad(void);
// Каталог данных: /var/mobile/Library/DesktopMode (настройки, свои картинки, пакеты приложений).
// Лежит вне пакета, поэтому обновление твика ничего здесь не стирает.
NSString *DMDataDirectory(void);
// Установленная версия DesktopMode (из базы dpkg), например "0.7.0-1"; "unknown", если не найдена
NSString *DMTweakVersion(void);
// Сравнение версий вида 1.2.3 (хвост после '-' и '+' игнорируется): -1, 0 или 1
NSInteger DMVersionCompare(NSString *a, NSString *b);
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
