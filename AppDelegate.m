#import "AppDelegate.h"
#import "PTControllers.h"

@implementation AppDelegate

- (BOOL)application:(UIApplication *)application didFinishLaunchingWithOptions:(NSDictionary *)launchOptions {
    self.window = [[UIWindow alloc] initWithFrame:UIScreen.mainScreen.bounds];

    NSArray *roots = @[[StatsVC new], [HousesVC new], [DebtVC new], [SettingsVC new]];
    NSArray *titles = @[@"Tổng quan", @"Nhà trọ", @"Công nợ", @"Cài đặt"];
    NSArray *icons = @[@"chart.bar.xaxis", @"house.fill", @"banknote", @"gearshape.fill"];

    NSMutableArray *navs = [NSMutableArray array];
    for (NSUInteger i = 0; i < roots.count; i++) {
        UINavigationController *nav = [[UINavigationController alloc] initWithRootViewController:roots[i]];
        nav.navigationBar.prefersLargeTitles = YES;
        nav.tabBarItem = [[UITabBarItem alloc] initWithTitle:titles[i]
                                                       image:[UIImage systemImageNamed:icons[i]]
                                                         tag:(NSInteger)i];
        [navs addObject:nav];
    }

    UITabBarController *tabs = [UITabBarController new];
    tabs.viewControllers = navs;

    self.window.rootViewController = tabs;
    self.window.tintColor = PTTint();
    PTApplyTheme(self.window);
    [self.window makeKeyAndVisible];
    return YES;
}

@end
