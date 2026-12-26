#import "LCKestrelIslandView.h"
#import "../../LiveContainer/utils.h"

@interface LCKestrelIslandView ()
@property (nonatomic) BOOL isOpen;
@property (nonatomic) CGRect area;
@property (nonatomic) CGFloat safeTop;
@property (nonatomic) UIView *closedView;
@property (nonatomic) UIImageView *closedIcon;
@property (nonatomic) UILabel *closedLeft;
@property (nonatomic) UILabel *closedRight;
@property (nonatomic) UIView *openView;
@property (nonatomic) UIImageView *artwork;
@property (nonatomic) UILabel *titleLabel;
@property (nonatomic) UILabel *detailLabel;
@property (nonatomic) UILabel *batteryLabel;
@property (nonatomic) UIStackView *buttons;
@property (nonatomic, nullable) NSTimer *timer;
@property (nonatomic) NSUInteger openGeneration;
@property (nonatomic) NSDateFormatter *clock;
@end

static const CGFloat LCIslandOpenHeight = 164;

@implementation LCKestrelIslandView

+ (BOOL)isEnabled {
    id value = [NSUserDefaults.lcSharedDefaults objectForKey:@"KestrelIslandOn"];
    return value ? [value boolValue] : YES;
}

- (instancetype)initWithFrame:(CGRect)frame {
    self = [super initWithFrame:frame];
    if (!self) {
        return nil;
    }
    self.backgroundColor = UIColor.blackColor;
    self.clipsToBounds = YES;
    self.layer.cornerCurve = kCACornerCurveContinuous;
    self.layer.borderColor = [UIColor colorWithWhite:1 alpha:0.14].CGColor;
    self.layer.borderWidth = 0.5;
    self.overrideUserInterfaceStyle = UIUserInterfaceStyleDark;
    UIDevice.currentDevice.batteryMonitoringEnabled = YES;
    self.clock = [NSDateFormatter new];
    self.clock.timeStyle = NSDateFormatterShortStyle;
    self.clock.dateStyle = NSDateFormatterNoStyle;

    [self buildClosed];
    [self buildOpen];

    UITapGestureRecognizer *tap = [[UITapGestureRecognizer alloc] initWithTarget:self action:@selector(tapped)];
    [self addGestureRecognizer:tap];
    UILongPressGestureRecognizer *hold = [[UILongPressGestureRecognizer alloc] initWithTarget:self action:@selector(held:)];
    hold.minimumPressDuration = 0.5;
    [self addGestureRecognizer:hold];
    UISwipeGestureRecognizer *up = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(close)];
    up.direction = UISwipeGestureRecognizerDirectionUp;
    [self addGestureRecognizer:up];
    UISwipeGestureRecognizer *down = [[UISwipeGestureRecognizer alloc] initWithTarget:self action:@selector(open)];
    down.direction = UISwipeGestureRecognizerDirectionDown;
    [self addGestureRecognizer:down];

    [self refresh];
    return self;
}

- (void)didMoveToWindow {
    [super didMoveToWindow];
    [self.timer invalidate];
    self.timer = nil;
    if (!self.window) {
        return;
    }
    __weak __typeof__(self) weakSelf = self;
    self.timer = [NSTimer scheduledTimerWithTimeInterval:2 repeats:YES block:^(NSTimer *timer) {
        [weakSelf refresh];
    }];
    self.timer.tolerance = 0.5;
}

- (void)dealloc {
    [_timer invalidate];
}

#pragma mark Parts

- (UILabel *)labelWithSize:(CGFloat)size weight:(UIFontWeight)weight alpha:(CGFloat)alpha {
    UILabel *label = [UILabel new];
    label.font = [UIFont monospacedDigitSystemFontOfSize:size weight:weight];
    label.textColor = [UIColor colorWithWhite:1 alpha:alpha];
    return label;
}

- (void)buildClosed {
    UIView *view = [UIView new];
    view.userInteractionEnabled = NO;
    self.closedIcon = [UIImageView new];
    self.closedIcon.contentMode = UIViewContentModeScaleAspectFill;
    self.closedIcon.clipsToBounds = YES;
    self.closedIcon.layer.cornerRadius = 4;
    self.closedIcon.tintColor = UIColor.systemPinkColor;
    self.closedLeft = [self labelWithSize:13 weight:UIFontWeightSemibold alpha:1];
    self.closedRight = [self labelWithSize:12 weight:UIFontWeightSemibold alpha:0.8];
    self.closedRight.textAlignment = NSTextAlignmentRight;
    [view addSubview:self.closedIcon];
    [view addSubview:self.closedLeft];
    [view addSubview:self.closedRight];
    [self addSubview:view];
    self.closedView = view;
}

- (void)buildOpen {
    UIView *view = [UIView new];
    view.alpha = 0;
    view.userInteractionEnabled = NO;
    self.artwork = [UIImageView new];
    self.artwork.contentMode = UIViewContentModeScaleAspectFill;
    self.artwork.clipsToBounds = YES;
    self.artwork.layer.cornerRadius = 11;
    self.artwork.layer.cornerCurve = kCACornerCurveContinuous;
    self.titleLabel = [self labelWithSize:17 weight:UIFontWeightSemibold alpha:1];
    self.detailLabel = [self labelWithSize:14 weight:UIFontWeightRegular alpha:0.65];
    self.batteryLabel = [self labelWithSize:13 weight:UIFontWeightSemibold alpha:0.85];
    self.batteryLabel.textAlignment = NSTextAlignmentRight;
    self.buttons = [[UIStackView alloc] initWithArrangedSubviews:@[
        [self buttonWithTitle:@"Home" symbol:@"house.fill" action:@selector(goHome)],
        [self buttonWithTitle:@"Switch" symbol:@"square.on.square" action:@selector(switchApps)],
        [self buttonWithTitle:@"Hide" symbol:@"eye.slash.fill" action:@selector(hideUntilReopened)],
    ]];
    self.buttons.distribution = UIStackViewDistributionFillEqually;
    self.buttons.spacing = 10;
    for (UIView *part in @[self.artwork, self.titleLabel, self.detailLabel, self.batteryLabel, self.buttons]) {
        [view addSubview:part];
    }
    [self addSubview:view];
    self.openView = view;
}

- (UIButton *)buttonWithTitle:(NSString *)title symbol:(NSString *)symbol action:(SEL)action {
    UIButtonConfiguration *look = UIButtonConfiguration.filledButtonConfiguration;
    look.image = [UIImage systemImageNamed:symbol];
    look.title = title;
    look.imagePadding = 6;
    look.cornerStyle = UIButtonConfigurationCornerStyleCapsule;
    look.baseBackgroundColor = [UIColor colorWithWhite:1 alpha:0.16];
    look.baseForegroundColor = UIColor.whiteColor;
    look.preferredSymbolConfigurationForImage = [UIImageSymbolConfiguration configurationWithPointSize:14 weight:UIImageSymbolWeightSemibold];
    look.contentInsets = NSDirectionalEdgeInsetsMake(12, 8, 12, 8);
    UIButton *button = [UIButton buttonWithConfiguration:look primaryAction:nil];
    button.titleLabel.adjustsFontSizeToFitWidth = YES;
    [button addTarget:self action:action forControlEvents:UIControlEventTouchUpInside];
    return button;
}

#pragma mark What it shows

// What the app tells iOS it's playing. The class is looked up only when the
// app already uses MediaPlayer, so nothing is loaded for the island's sake.
- (nullable NSDictionary *)nowPlaying {
    Class center = NSClassFromString(@"MPNowPlayingInfoCenter");
    if (![center respondsToSelector:NSSelectorFromString(@"defaultCenter")]) {
        return nil;
    }
    id info = [[center valueForKey:@"defaultCenter"] valueForKey:@"nowPlayingInfo"];
    if (![info isKindOfClass:NSDictionary.class] || ![info[@"title"] isKindOfClass:NSString.class] || ![info[@"title"] length]) {
        return nil;
    }
    return info;
}

- (nullable UIImage *)artworkFrom:(NSDictionary *)info {
    id artwork = info[@"artwork"];
    SEL selector = NSSelectorFromString(@"imageWithSize:");
    if (![artwork respondsToSelector:selector]) {
        return nil;
    }
    UIImage *(*imageWithSize)(id, SEL, CGSize) = (UIImage *(*)(id, SEL, CGSize))[artwork methodForSelector:selector];
    UIImage *image = imageWithSize(artwork, selector, CGSizeMake(108, 108));
    return [image isKindOfClass:UIImage.class] ? image : nil;
}

- (void)refresh {
    if (self.hidden) {
        return;
    }
    NSString *time = [self.clock stringFromDate:NSDate.date];
    UIDevice *device = UIDevice.currentDevice;
    BOOL charging = device.batteryState == UIDeviceBatteryStateCharging || device.batteryState == UIDeviceBatteryStateFull;
    NSString *battery = device.batteryLevel < 0 ? @"" : [NSString stringWithFormat:@"%@%.0f%%", charging ? @"⚡︎" : @"", device.batteryLevel * 100];
    self.batteryLabel.text = battery;
    self.batteryLabel.textColor = charging ? UIColor.systemGreenColor : [UIColor colorWithWhite:1 alpha:0.85];
    self.closedRight.textColor = self.batteryLabel.textColor;

    NSDictionary *playing = nil;
    @try {
        playing = self.nowPlaying;
    } @catch (NSException *exception) {
        playing = nil;
    }
    if (playing) {
        UIImage *image = [self artworkFrom:playing];
        NSString *artist = [playing[@"artist"] isKindOfClass:NSString.class] ? playing[@"artist"] : @"";
        self.closedIcon.image = image ?: [UIImage systemImageNamed:@"music.note"];
        self.closedLeft.text = playing[@"title"];
        self.closedRight.text = @"";
        self.artwork.image = self.closedIcon.image;
        self.titleLabel.text = playing[@"title"];
        self.detailLabel.text = artist.length ? artist : time;
    } else {
        NSBundle *app = NSBundle.mainBundle;
        self.closedIcon.image = nil;
        self.closedLeft.text = time;
        self.closedRight.text = battery;
        self.artwork.image = nil;
        self.titleLabel.text = [app objectForInfoDictionaryKey:@"CFBundleDisplayName"] ?: [app objectForInfoDictionaryKey:@"CFBundleName"] ?: @"App";
        self.detailLabel.text = time;
    }
    self.accessibilityLabel = [NSString stringWithFormat:@"Kestrel Island, %@, %@", self.closedLeft.text ?: @"", battery];
    [self layoutParts];
}

#pragma mark Layout

// Same numbers as KIslandPlace in Kestrel OS, so the island stays in the same
// spot going in and out of apps.
- (CGRect)targetFrame {
    CGFloat top, height;
    if (self.safeTop >= 51) {
        top = 11;
        height = 37;
    } else if (self.safeTop >= 44) {
        top = self.safeTop + 2;
        height = 30;
    } else {
        height = MIN(28, MAX(24, self.safeTop - 4));
        top = MAX(2, (self.safeTop - height) / 2);
    }
    CGFloat room = self.area.size.width - 24;
    // Wider over an iPhone's own island, so both ends show beside the camera.
    CGFloat width = MIN(room, self.isOpen ? 380 : (self.safeTop >= 51 ? 236 : 150));
    if (self.isOpen) {
        height = LCIslandOpenHeight + (self.safeTop >= 51 ? 20 : 0);
    }
    return CGRectMake((self.area.size.width - width) / 2, top, width, height);
}

- (void)layoutInBounds:(CGRect)bounds safeTop:(CGFloat)safeTop {
    self.area = bounds;
    self.safeTop = safeTop;
    [self place];
}

- (void)place {
    CGRect target = self.targetFrame;
    // Not `frame`, which means nothing while a press scales the island.
    self.bounds = CGRectMake(0, 0, target.size.width, target.size.height);
    self.center = CGPointMake(CGRectGetMidX(target), CGRectGetMidY(target));
    self.layer.cornerRadius = self.isOpen ? 34 : target.size.height / 2;
    [self layoutParts];
}

- (void)layoutParts {
    CGSize size = self.bounds.size;
    self.closedView.frame = CGRectMake(0, 0, size.width, self.isOpen ? 36 : size.height);
    CGFloat height = self.closedView.bounds.size.height, left = 12;
    if (self.closedIcon.image) {
        self.closedIcon.frame = CGRectMake(left, (height - 18) / 2, 18, 18);
        left += 24;
    }
    CGFloat right = self.closedRight.text.length ? 58 : 0;
    self.closedRight.frame = CGRectMake(size.width - 12 - right, 0, right, height);
    self.closedLeft.frame = CGRectMake(left, 0, MAX(0, size.width - left - 14 - right), height);

    CGFloat top = self.safeTop >= 51 ? 38 : 18, inset = 18;
    self.openView.frame = CGRectMake(0, 0, size.width, size.height);
    CGFloat textLeft = inset;
    if (self.artwork.image) {
        self.artwork.frame = CGRectMake(inset, top, 54, 54);
        textLeft += 66;
    }
    self.batteryLabel.frame = CGRectMake(size.width - inset - 64, top + 4, 64, 20);
    CGFloat textWidth = MAX(0, size.width - textLeft - inset - 70);
    self.titleLabel.frame = CGRectMake(textLeft, top + 4, textWidth, 22);
    self.detailLabel.frame = CGRectMake(textLeft, top + 28, textWidth, 20);
    self.buttons.frame = CGRectMake(inset, size.height - 18 - 44, MAX(0, size.width - inset * 2), 44);
}

#pragma mark Opening and closing

- (void)setOpen:(BOOL)open {
    if (self.isOpen == open) {
        return;
    }
    self.isOpen = open;
    NSUInteger generation = ++self.openGeneration;
    [self refresh];
    void (^change)(void) = ^{
        [self place];
        self.closedView.alpha = open ? 0 : 1;
        self.openView.alpha = open ? 1 : 0;
    };
    self.openView.userInteractionEnabled = open;
    if (UIAccessibilityIsReduceMotionEnabled()) {
        [UIView animateWithDuration:0.2 animations:change];
    } else {
        [UIView animateWithDuration:0.46 delay:0 usingSpringWithDamping:0.78 initialSpringVelocity:0
                            options:UIViewAnimationOptionBeginFromCurrentState | UIViewAnimationOptionAllowUserInteraction
                         animations:change completion:nil];
    }
    if (open) {
        // Closes by itself, so it never stays over the app.
        __weak __typeof__(self) weakSelf = self;
        dispatch_after(dispatch_time(DISPATCH_TIME_NOW, (int64_t)(6 * NSEC_PER_SEC)), dispatch_get_main_queue(), ^{
            if (weakSelf.openGeneration == generation) {
                [weakSelf close];
            }
        });
    }
}

- (void)tick:(UIImpactFeedbackStyle)style {
    [[[UIImpactFeedbackGenerator alloc] initWithStyle:style] impactOccurred];
}

- (void)tapped {
    [self tick:UIImpactFeedbackStyleLight];
    [self setOpen:!self.isOpen];
}

- (void)open {
    if (!self.isOpen) {
        [self tick:UIImpactFeedbackStyleLight];
        [self setOpen:YES];
    }
}

- (void)close {
    [self setOpen:NO];
}

- (void)held:(UILongPressGestureRecognizer *)recognizer {
    if (recognizer.state == UIGestureRecognizerStateBegan && !self.isOpen) {
        [self goHome];
    }
}

- (void)goHome {
    [self tick:UIImpactFeedbackStyleMedium];
    [self close];
    if (self.homeHandler) {
        self.homeHandler();
    }
}

- (void)switchApps {
    [self tick:UIImpactFeedbackStyleLight];
    [self close];
    if (self.switchHandler) {
        self.switchHandler();
    }
}

// Out of the way until this app closes; the next app shows it again.
- (void)hideUntilReopened {
    [self tick:UIImpactFeedbackStyleLight];
    self.openGeneration += 1;
    [UIView animateWithDuration:0.25 animations:^{
        self.alpha = 0;
        self.transform = CGAffineTransformMakeScale(0.4, 0.4);
    } completion:^(BOOL finished) {
        self.hidden = YES;
        self.transform = CGAffineTransformIdentity;
        [self.timer invalidate];
        self.timer = nil;
    }];
}

- (BOOL)isAccessibilityElement {
    return !self.isOpen;
}

- (UIAccessibilityTraits)accessibilityTraits {
    return UIAccessibilityTraitButton;
}

- (BOOL)accessibilityActivate {
    [self tapped];
    return YES;
}

@end
