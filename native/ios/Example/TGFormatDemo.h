#import <TangeAds/TangeAds.h>

typedef NS_ENUM(NSInteger, TGDemoFormat) {
    TGDemoFormatNative,
    TGDemoFormatBanner,
    TGDemoFormatReward,
};

/// A single pushed page owns its advertising sessions.
@interface TGFormatDemo : UIViewController
- (instancetype)initWithFormat:(TGDemoFormat)format authorized:(BOOL (^)(void))authorized;
@end
