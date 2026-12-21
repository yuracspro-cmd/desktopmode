#import <UIKit/UIKit.h>
#import "DMWindowView.h"

// Файлы: список папок, двойной клик открывает папку
@interface DMFilesContent : UIView <UITableViewDataSource, DMPointerTarget>
@end

// Заметки: поле ввода для проверки клавиатуры (экранной и Bluetooth)
@interface DMNotesContent : UIView
@property (nonatomic, strong, readonly) UITextView *textView;
@end



// Браузер: адресная строка, назад/вперёд/обновить, страница (UIWebView)
@interface DMBrowserContent : UIView
@end

// Настройки: боковое меню с вкладками (About, Wallpaper, Dock, Display, ...)
@interface DMSettingsContent : UIView
@property (nonatomic, assign) CGSize screenSize;
@property (nonatomic, assign) CGFloat screenScale;
@property (nonatomic, copy) void (^onChange)(NSString *key);
@end
