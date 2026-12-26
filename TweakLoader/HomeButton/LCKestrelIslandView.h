@import UIKit;

NS_ASSUME_NONNULL_BEGIN

// Kestrel OS: Kestrel Island inside an app. Closed, it shows the time and the
// battery, or what the app is playing. Tap it to open it for Home, Switch
// Apps and Hide; swipe it up to close it; hold it to go home at once.
@interface LCKestrelIslandView : UIView

@property (nonatomic, copy, nullable) void (^homeHandler)(void);
@property (nonatomic, copy, nullable) void (^switchHandler)(void);

// Whether the island is turned on in Kestrel OS.
+ (BOOL)isEnabled;

// Puts it at the top of its superview, for the safe area given.
- (void)layoutInBounds:(CGRect)bounds safeTop:(CGFloat)safeTop;

@end

NS_ASSUME_NONNULL_END
