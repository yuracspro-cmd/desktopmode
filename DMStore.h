#import <UIKit/UIKit.h>
#import "DMWindowView.h"

@class DMDesktopView;

// Store: каталог приложений .dmapp с сайта проекта (GitHub Pages).
// Адрес каталога можно поменять ключом "storeURL" в /var/mobile/DesktopMode/settings.plist.
@interface DMStoreContent : UIView <UITableViewDataSource, DMPointerTarget>
@property (nonatomic, weak) DMDesktopView *desktop;
@end
