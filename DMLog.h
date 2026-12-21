#import <Foundation/Foundation.h>

#ifdef __cplusplus
extern "C" {
#endif

// Пишет в системный лог и в /var/mobile/DesktopMode.log
void DMLog(NSString *fmt, ...);

#ifdef __cplusplus
}
#endif
