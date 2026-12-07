#import "GeneratedPluginRegistrant.h"

#if __has_include(<TangeAds/TangeAds.h>)
#import <TangeAds/TangeAds.h>
#endif
static inline void TGDemoReportPushOpen(void) {
#ifdef TANGE_ADS_HAS_OPEN_SOURCE
    [TangeAds reportOpenSource:TGAppOpenSourcePushNotification];
#endif
}
