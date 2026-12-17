#import "TGFormatDemo.h"

@interface TGFormatDemo ()
@property(nonatomic, assign) NSUInteger inlineGeneration;
@property(nonatomic) TGDemoFormat format;
@property(nonatomic, copy) BOOL (^authorized)(void);
@property(nonatomic, strong) UITextField *placement;
@property(nonatomic, strong) UILabel *status, *count;
@property(nonatomic, strong) UIButton *loadButton, *showButton;
@property(nonatomic, strong) UISegmentedControl *style;
@property(nonatomic, strong) UIView *slot;
@property(nonatomic, strong) NSLayoutConstraint *slotHeight;
@property(nonatomic, strong) TGNativeAdController *nativeAd;
@property(nonatomic, strong) TGBannerAdController *banner;
@property(nonatomic, strong) TGRewardVideoController *reward;
@property(nonatomic, strong) NSMutableArray<NSString *> *history;
@property(nonatomic) NSInteger rewards;
@end

@implementation TGFormatDemo
- (instancetype)initWithFormat:(TGDemoFormat)format authorized:(BOOL (^)(void))authorized {
    if ((self = [super initWithNibName:nil bundle:nil])) {
        _format = format;
        _authorized = [authorized copy];
        _history = [NSMutableArray array];
    }
    return self;
}
- (UIButton *)button:(NSString *)text action:(SEL)action {
    UIButtonConfiguration *config = UIButtonConfiguration.tintedButtonConfiguration;
    config.title = text;
    config.buttonSize = UIButtonConfigurationSizeLarge;
    UIButton *button = [UIButton buttonWithConfiguration:config primaryAction:nil];
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}
- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @[@"原生广告", @"横幅广告", @"激励视频"][self.format];
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    BOOL rewarded = self.format == TGDemoFormatReward;
    UILabel *hint = [UILabel new];
    hint.numberOfLines = 0;
    hint.text = rewarded ? @"填写业务广告位，加载就绪后再展示。仅奖励回调计入奖励。" : @"可填写业务广告位，留空使用 SDK 默认位。";
    self.placement = [UITextField new];
    self.placement.borderStyle = UITextBorderStyleRoundedRect;
    self.placement.placeholder = rewarded ? @"业务广告位（必填）" : @"业务广告位（选填）";
    self.placement.autocorrectionType = UITextAutocorrectionTypeNo;
    self.placement.autocapitalizationType = UITextAutocapitalizationTypeNone;
    self.placement.clearButtonMode = UITextFieldViewModeWhileEditing;
    self.status = [UILabel new];
    self.status.numberOfLines = 0;
    self.status.textColor = UIColor.secondaryLabelColor;
    self.status.text = @"等待操作";
    UIStackView *stack = [[UIStackView alloc] initWithArrangedSubviews:@[hint, self.placement, self.status]];
    stack.axis = UILayoutConstraintAxisVertical;
    stack.spacing = 14;
    if (rewarded) {
        self.count = [UILabel new];
        self.count.text = @"本次奖励 0 次";
        self.loadButton = [self button:@"加载激励视频" action:@selector(loadReward)];
        self.showButton = [self button:@"展示激励视频" action:@selector(showReward)];
        self.showButton.enabled = NO;
        [stack addArrangedSubview:self.count];
        [stack addArrangedSubview:self.loadButton];
        [stack addArrangedSubview:self.showButton];
        [stack addArrangedSubview:[self button:@"取消并释放" action:@selector(cancelReward)]];
    } else {
        if (self.format == TGDemoFormatNative) {
            self.style = [[UISegmentedControl alloc] initWithItems:@[@"标题在上", @"图左文右", @"媒体与底栏"]];
            self.style.selectedSegmentIndex = 0;
            [stack addArrangedSubview:self.style];
        }
        [stack addArrangedSubview:[self button:@"加载并展示 / 刷新" action:@selector(loadInline)]];
        [stack addArrangedSubview:[self button:@"移除广告" action:@selector(removeInline)]];
        self.slot = [UIView new];
        self.slotHeight = [self.slot.heightAnchor constraintEqualToConstant:60];
        self.slotHeight.active = YES;
        [stack addArrangedSubview:self.slot];
    }
    UIScrollView *scroll = [UIScrollView new];
    scroll.translatesAutoresizingMaskIntoConstraints = NO;
    scroll.keyboardDismissMode = UIScrollViewKeyboardDismissModeOnDrag;
    [self.view addSubview:scroll];
    stack.translatesAutoresizingMaskIntoConstraints = NO;
    [scroll addSubview:stack];
    UILayoutGuide *area = self.view.safeAreaLayoutGuide;
    [NSLayoutConstraint activateConstraints:@[
        [scroll.leadingAnchor constraintEqualToAnchor:area.leadingAnchor],
        [scroll.trailingAnchor constraintEqualToAnchor:area.trailingAnchor],
        [scroll.topAnchor constraintEqualToAnchor:area.topAnchor],
        [scroll.bottomAnchor constraintEqualToAnchor:area.bottomAnchor],
        [stack.leadingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.leadingAnchor constant:20],
        [stack.trailingAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.trailingAnchor constant:-20],
        [stack.topAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.topAnchor constant:20],
        [stack.bottomAnchor constraintEqualToAnchor:scroll.contentLayoutGuide.bottomAnchor constant:-20],
        [stack.widthAnchor constraintEqualToAnchor:scroll.frameLayoutGuide.widthAnchor constant:-40]
    ]];
}
- (void)report:(NSString *)message {
    [self.history insertObject:message atIndex:0];
    if (self.history.count > 5) [self.history removeLastObject];
    self.status.text = [self.history componentsJoinedByString:@"\n"];
}
- (BOOL)canRequest {
    [self.view endEditing:YES];
    if (!self.authorized() || !TangeAds.isInitialized) {
        [self report:@"请在首页同意并初始化 SDK"];
        return NO;
    }
    if (!TangeAds.isAdsEnabled) {
        [self report:@"请在首页开启广告总开关"];
        return NO;
    }
    return YES;
}
- (void)receive:(NSDictionary *)event {
    if ([event[@"height"] doubleValue] > 0) self.slotHeight.constant = [event[@"height"] doubleValue];
    if ([event[@"stage"] isEqual:@"size"]) return;
    NSMutableArray *parts = [NSMutableArray array];
    for (NSString *key in @[@"stage", @"reason", @"errorCode"]) {
        if ([event[key] isKindOfClass:NSString.class] && [event[key] length]) [parts addObject:event[key]];
    }
    [self report:[parts componentsJoinedByString:@" · "]];
}
- (void)loadInline {
    if (![self canRequest]) return;
    [self releaseInline];
    [self.view layoutIfNeeded];
    __weak typeof(self) weakSelf = self;
    NSUInteger generation = self.inlineGeneration;
    void (^event)(NSDictionary *) = ^(NSDictionary *info) {
        if (weakSelf.inlineGeneration == generation) [weakSelf receive:info];
    };
    if (self.format == TGDemoFormatBanner) {
        self.banner = [TangeAds showBanner:self container:self.slot placementID:self.placement.text eventHandler:event];
    } else {
        self.nativeAd = [TangeAds showNativeAd:self container:self.slot placementID:self.placement.text
            style:(TGNativeAdLayoutStyle)self.style.selectedSegmentIndex eventHandler:event];
    }
}
- (void)releaseInline {
    self.inlineGeneration++;
    if (_nativeAd) [TangeAds releaseNativeAd:_nativeAd];
    if (_banner) [TangeAds releaseBanner:_banner];
    _nativeAd = nil;
    _banner = nil;
    self.slotHeight.constant = 60;
}
- (void)removeInline { [self releaseInline]; [self report:@"已移除"]; }
- (void)setSession:(TGRewardVideoController *)session {
    self.reward = session;
    self.loadButton.enabled = self.placement.enabled = session == nil;
    self.showButton.enabled = session.isReady;
}
- (void)loadReward {
    if (![self canRequest] || self.reward) return;
    TGRewardVideoController *session = [TangeAds createRewardVideo:self.placement.text];
    if (!session.placementID.length) { [self report:@"请填写激励视频业务广告位"]; return; }
    [self setSession:session];
    [self report:@"加载中"];
    __weak typeof(self) weakSelf = self;
    __weak TGRewardVideoController *expected = session;
    [TangeAds loadRewardVideo:session completion:^(NSDictionary *result) {
        typeof(self) self = weakSelf;
        if (!expected || self.reward != expected) return;
        [self setSession:self.reward.isReady ? self.reward : nil];
        [self receive:result];
    }];
}
- (void)showReward {
    if (![self canRequest] || !self.reward.isReady) return;
    self.showButton.enabled = NO;
    __weak typeof(self) weakSelf = self;
    __weak TGRewardVideoController *expected = self.reward;
    [TangeAds showRewardVideo:self.reward fromViewController:self onReward:^{
        typeof(self) self = weakSelf;
        if (!expected || self.reward != expected) return;
        self.rewards += 1;
        self.count.text = [NSString stringWithFormat:@"本次奖励 %ld 次", (long)self.rewards];
    } completion:^(NSDictionary *result) {
        typeof(self) self = weakSelf;
        if (!expected || self.reward != expected) return;
        [self setSession:nil];
        [self receive:result];
    }];
}
- (void)cancelReward {
    TGRewardVideoController *session = self.reward;
    [self setSession:nil];
    if (session) [TangeAds cancelRewardVideo:session];
    [self report:@"已取消"];
}
- (void)viewDidDisappear:(BOOL)animated {
    [super viewDidDisappear:animated];
    [self.nativeAd setRefreshVisible:NO];
    if (self.isMovingFromParentViewController || self.navigationController.isBeingDismissed) {
        [self releaseInline];
        if (self.reward) [self cancelReward];
    }
}
- (void)viewDidAppear:(BOOL)animated {
    [super viewDidAppear:animated];
    [self.nativeAd setRefreshVisible:YES];
}
- (void)dealloc {
    if (_reward) [TangeAds cancelRewardVideo:_reward];
    if (_banner) [TangeAds releaseBanner:_banner];
    if (_nativeAd) [TangeAds releaseNativeAd:_nativeAd];
}
@end
