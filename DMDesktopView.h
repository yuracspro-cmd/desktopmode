#import <UIKit/UIKit.h>

// Рабочий стол на внешнем экране: обои, меню сверху, док, окна и курсор.
// Весь ввод идёт сюда от тачпада на телефоне (DMTouchpad) без приватных API.
@interface DMDesktopView : UIView

// Окно, в котором лежит этот стол (нужно, чтобы сделать его "ключевым" для Bluetooth-клавиатуры)
@property (nonatomic, weak) UIWindow *hostWindow;

@property (nonatomic, readonly) CGPoint cursor;

// Включает/выключает увеличение иконок дока под курсором
@property (nonatomic, assign) BOOL magnify;

// Второй рабочий стол (для меню Window -> перенос окна между экранами)
@property (nonatomic, weak) DMDesktopView *partner;

// YES: стол лежит на экране самого устройства и управляется пальцем напрямую
@property (nonatomic, assign) BOOL directTouch;

// Есть ли сейчас поле ввода, в которое идёт набор с клавиатуры
- (BOOL)hasInputFocus;

// Переносит все окна на второй стол (при закрытии режима "второй экран")
- (void)moveAllWindowsToPartner;

- (void)moveCursorBy:(CGPoint)delta;
- (void)pointerDown;
- (void)pointerUp;
- (void)secondaryClick;
- (void)scrollBy:(CGPoint)delta;

- (void)typeText:(NSString *)text;
- (void)deleteBackward;
- (void)pressReturn;

- (void)openApp:(NSString *)appId;

// Список приложений изменился (Store поставил или удалил пакет): пересканировать и перестроить док
- (void)appsDidChange;

// Снять фокус ввода и вернуть системе ключевое окно (при блокировке экрана)
- (void)releaseInput;

@end
