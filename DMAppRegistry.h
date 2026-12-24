#import <UIKit/UIKit.h>
#import "DMIcons.h"

@class DMDesktopView;

// Каталог, куда Store устанавливает пакеты: /var/mobile/Library/DesktopMode/Apps (доступен на запись пользователю mobile)
FOUNDATION_EXPORT NSString *DMUserAppsDirectory(void);
// Иконка-заглушка: цветная плашка с первой буквой названия
FOUNDATION_EXPORT UIImage *DMMakeLetterIcon(NSString *name, NSString *key, CGFloat size);

// Необязательные методы, которые может реализовать вью-содержимое приложения
@protocol DMAppContent <NSObject>
@optional
// Окно приложения закрывается
- (void)dm_appWillClose;
@end

// Описание одного приложения рабочего стола (встроенного или из пакета .dmapp)
@interface DMAppInfo : NSObject
@property (nonatomic, copy) NSString *appId;
@property (nonatomic, copy) NSString *name;
@property (nonatomic, copy) NSString *version;        // для пакетов: DMAppVersion или CFBundleVersion
@property (nonatomic, assign) CGSize defaultSize;     // размер содержимого окна
@property (nonatomic, assign) BOOL inDock;
@property (nonatomic, assign) BOOL builtin;
@property (nonatomic, assign) DMIconKind iconKind;    // для встроенных
@property (nonatomic, copy) NSString *bundlePath;     // для пакетов .dmapp
@property (nonatomic, copy) UIView *(^factory)(CGSize size, DMDesktopView *desktop);   // для встроенных
@end

// Каталог приложений. Встроенные регистрируются кодом, остальные ищутся в каталогах:
//   /var/mobile/Library/DesktopMode/Apps/*.dmapp   (Store и ваши, приоритет)
//   /var/mobile/DesktopMode/Apps/*.dmapp           (старое место, тоже читается)
//   /Library/DesktopMode/Apps/*.dmapp      (из пакетов)
// Формат пакета см. docs/APPS.md
@interface DMAppRegistry : NSObject

+ (instancetype)shared;

- (void)registerBuiltin:(DMAppInfo *)app;

// Пересканировать каталоги с пакетами .dmapp
- (void)reload;

@property (nonatomic, readonly) NSArray<DMAppInfo *> *apps;
@property (nonatomic, readonly) NSArray<DMAppInfo *> *dockApps;

- (DMAppInfo *)appForId:(NSString *)appId;
- (UIImage *)iconForApp:(DMAppInfo *)app size:(CGFloat)size;
- (void)clearIconCache;

// Создаёт содержимое окна. Если пакет не загрузился, возвращает вью с текстом ошибки.
- (UIView *)makeContentForApp:(DMAppInfo *)app size:(CGSize)size desktop:(DMDesktopView *)desktop;

@end
