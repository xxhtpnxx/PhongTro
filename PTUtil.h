#import <UIKit/UIKit.h>

// Formatting
NSString *PTMoney(double v);              // 2500000 -> "2.500.000 đ"
NSString *PTNumber(double v);             // 2500000 -> "2.500.000"
NSString *PTQty(double v);                // 2 -> "2", 2.5 -> "2,5"
NSString *PTK(double v);                  // 2500000 -> "2.500k"
NSString *PTToday(void);                  // dd/MM/yyyy
NSString *PTMonth(void);                  // MM/yyyy
NSString *PTMonthOffset(NSInteger months);
double PTNum(NSString *s);                // "3.500 đ" -> 3500

// Colors (adapt to light / dark)
UIColor *PTTint(void);
UIColor *PTDebtBG(void);
UIColor *PTHeadBG(void);
UIColor *PTZebra(void);
UIColor *PTKindColor(NSInteger kind);
NSString *PTKindName(NSInteger kind);
void PTApplyTheme(UIWindow *window);      // 0 auto, 1 light, 2 dark (NSUserDefaults "theme")

// Dialogs
// fields: @[ @[placeholder, text, @(kind)] ]  kind: 0 text, 1 number, 2 phone
void PTPrompt(UIViewController *vc, NSString *title, NSString *msg,
              NSArray<NSArray *> *fields, void (^done)(NSArray<NSString *> *values));
void PTAlert(UIViewController *vc, NSString *title, NSString *msg);
// items: @[ @[title, @(UIAlertActionStyle), ^{ ... }] ]
void PTSheet(UIViewController *vc, NSString *title, UIView *source, NSArray<NSArray *> *items);
void PTRefreshBadge(UIViewController *vc);
