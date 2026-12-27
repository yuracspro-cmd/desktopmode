#import <UIKit/UIKit.h>

// Тема оформления: светлая или тёмная. Выбор хранится в настройках (ключ "darkTheme": 0 светлая, 1 тёмная)
// и не теряется при обновлении твика. При смене темы рассылается DMThemeDidChangeNotification.

FOUNDATION_EXPORT NSString *const DMThemeDidChangeNotification;

typedef NS_ENUM(NSInteger, DMThemeRole) {
    DMThemeBackground,      // основной фон содержимого окна
    DMThemeSidebar,         // боковая панель
    DMThemeCard,            // карточки и плашки
    DMThemeText,            // основной текст
    DMThemeSecondaryText,   // второстепенный текст
    DMThemeSeparator,       // разделители
    DMThemeAccent,          // акцентный цвет (синий)
    DMThemeSelection,       // выделенная строка в списке
    DMThemeButton           // фон кнопок-«пилюль»
};

FOUNDATION_EXPORT BOOL DMThemeIsDark(void);
FOUNDATION_EXPORT UIColor *DMThemeColor(DMThemeRole role);

// Перекрашивает серые цвета во вью и во всех вложенных (оттенки серого переворачиваются, цветные остаются).
// Исходные цвета запоминаются, поэтому вызов можно повторять при каждой смене темы.
FOUNDATION_EXPORT void DMThemeApplyToView(UIView *root);

// Пометить вью (UILabel, UITextView, UITextField, UIButton), у которого цвет текста уже выбран по теме через
// DMThemeColor: DMThemeApplyToView не будет его перекрашивать (иначе цвет перевернётся второй раз).
FOUNDATION_EXPORT void DMThemeSkipTextColor(UIView *v);
