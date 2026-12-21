#import <UIKit/UIKit.h>

// Если вью (или его родитель внутри окна) реализует этот метод,
// рабочий стол передаст ему клик курсора. Точка в координатах самого вью.
@protocol DMPointerTarget <NSObject>
@optional
- (void)dm_clickAtPoint:(CGPoint)p count:(NSInteger)count;
// После клика: нужно ли отдать этому вью ввод с клавиатуры (поле ввода на веб-странице)
- (BOOL)dm_wantsKeyInput;
@end

// Маска краёв окна для изменения размера (как в macOS: любой край и любой угол)
typedef NS_OPTIONS(NSUInteger, DMResizeEdge) {
    DMEdgeNone   = 0,
    DMEdgeLeft   = 1 << 0,
    DMEdgeRight  = 1 << 1,
    DMEdgeTop    = 1 << 2,
    DMEdgeBottom = 1 << 3
};

typedef NS_ENUM(NSInteger, DMWindowZone) {
    DMZoneNone = 0,
    DMZoneTitle,
    DMZoneClose,
    DMZoneMinimize,
    DMZoneZoom,
    DMZoneResize,
    DMZoneContent
};

@interface DMWindowView : UIView

@property (nonatomic, copy) NSString *appId;
@property (nonatomic, copy) NSString *title;
@property (nonatomic, strong, readonly) UIView *contentView;
@property (nonatomic, assign) BOOL active;
@property (nonatomic, assign) BOOL zoomed;
@property (nonatomic, assign) CGRect restoreFrame;

// frame включает заголовок; content ставится ниже заголовка
- (instancetype)initWithAppId:(NSString *)appId
                        title:(NSString *)title
                        frame:(CGRect)frame
                      content:(UIView *)content;

// Точка в координатах самого окна
- (DMWindowZone)zoneAtPoint:(CGPoint)p;

// Какие края окна затронуты в этой точке (точка в координатах окна); 0, если не у края
- (DMResizeEdge)resizeEdgesAtPoint:(CGPoint)p;

+ (CGFloat)titleBarHeight;

@end
