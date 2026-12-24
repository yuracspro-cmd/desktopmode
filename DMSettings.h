#import <Foundation/Foundation.h>

// Простые настройки в файле /var/mobile/DesktopMode/settings.plist
@interface DMSettings : NSObject
+ (instancetype)shared;
- (BOOL)boolForKey:(NSString *)key default:(BOOL)def;
- (NSInteger)intForKey:(NSString *)key default:(NSInteger)def;
- (void)setBool:(BOOL)v forKey:(NSString *)key;
- (NSString *)stringForKey:(NSString *)key;   // nil, если нет
- (void)setInt:(NSInteger)v forKey:(NSString *)key;
@end

#ifdef __cplusplus
extern "C" {
#endif

// 0 = Power saving, 1 = Balanced, 2 = Performance
NSInteger DMPerfMode(void);
// Длительность анимации: в режиме экономии 0 (без анимаций)
double DMAnimDuration(double normal);

#ifdef __cplusplus
}
#endif
