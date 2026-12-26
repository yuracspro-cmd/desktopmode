#import <UIKit/UIKit.h>

typedef NS_ENUM(NSInteger, DMIconKind) {
    DMIconFiles = 0,
    DMIconNotes = 1,
    DMIconSettings = 2,
    DMIconBrowser = 3,
    DMIconLaunchpad = 4,
    DMIconStore = 5
};

#ifdef __cplusplus
extern "C" {
#endif

// Все картинки рисуются кодом: оригинальные, не копии чужих иконок и обоев.
UIImage *DMMakeAppIcon(DMIconKind kind, CGFloat size);
UIImage *DMMakeCursorImage(CGFloat scale);
// Курсор изменения размера окна, точка нажатия в центре картинки.
// kind: 0 влево-вправо, 1 вверх-вниз, 2 диагональ \ (левый верхний и правый нижний угол), 3 диагональ / (правый верхний и левый нижний)
UIImage *DMMakeResizeCursorImage(NSInteger kind, CGFloat scale);
UIImage *DMMakeWallpaper(CGSize size);
UIImage *DMMakeRowGlyph(BOOL folder, CGFloat size);

// Ваши картинки: /var/mobile/DesktopMode/icons/<name>.png (или .jpg).
// Имена: files notes settings browser launchpad store apple folder file cursor
// Если файла нет, берётся нарисованная кодом иконка.
UIImage *DMUserImage(NSString *name);
UIImage *DMIconNamed(NSString *name, DMIconKind fallback, CGFloat size);
void DMClearIconCache(void);

// Очень мягкая версия картинки (для фона Launchpad): рисуется в уменьшенном виде, GPU растягивает.
UIImage *DMMakeSoftImage(UIImage *src, CGFloat divisor);

// Ваши обои: /var/mobile/DesktopMode/wallpaper.jpg (или .png). nil, если файла нет.
UIImage *DMLoadUserWallpaper(CGSize size);

#ifdef __cplusplus
}
#endif
