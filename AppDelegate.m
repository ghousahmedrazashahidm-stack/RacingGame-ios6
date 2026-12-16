#import "AppDelegate.h"
#import "GameView.h"

@implementation GameViewController

- (void)loadView {
    CGRect b = [UIScreen mainScreen].bounds;
    // landscape frame
    CGFloat w = MAX(b.size.width, b.size.height), h = MIN(b.size.width, b.size.height);
    self.view = [[GameView alloc] initWithFrame:CGRectMake(0, 0, w, h)];
}

- (BOOL)shouldAutorotate { return YES; }
- (UIInterfaceOrientationMask)supportedInterfaceOrientations { return UIInterfaceOrientationMaskLandscape; }
// iOS 5 and older
- (BOOL)shouldAutorotateToInterfaceOrientation:(UIInterfaceOrientation)o { return UIInterfaceOrientationIsLandscape(o); }
- (BOOL)prefersStatusBarHidden { return YES; }

@end

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:[UIScreen mainScreen].bounds];
    self.window.rootViewController = [[GameViewController alloc] init];
    [self.window makeKeyAndVisible];
    application.idleTimerDisabled = YES;
    return YES;
}

@end
