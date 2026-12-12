#import "PTUtil.h"
#import "PTStore.h"

static NSNumberFormatter *PTFormatter(void) {
    static NSNumberFormatter *f;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        f = [NSNumberFormatter new];
        f.numberStyle = NSNumberFormatterDecimalStyle;
        f.groupingSeparator = @".";
        f.decimalSeparator = @",";
        f.maximumFractionDigits = 0;
    });
    return f;
}

NSString *PTNumber(double v) { return [PTFormatter() stringFromNumber:@(round(v))]; }
NSString *PTMoney(double v) { return [PTNumber(v) stringByAppendingString:@" đ"]; }

NSString *PTQty(double v) {
    if (fabs(v - round(v)) < 0.001) return PTNumber(v);
    return [[NSString stringWithFormat:@"%.1f", v] stringByReplacingOccurrencesOfString:@"." withString:@","];
}

NSString *PTK(double v) {
    if (fabs(v) < 1000) return PTNumber(v);
    return [PTNumber(round(v / 1000)) stringByAppendingString:@"k"];
}

static NSString *PTFormat(NSDate *d, NSString *fmt) {
    NSDateFormatter *f = [NSDateFormatter new];
    f.dateFormat = fmt;
    return [f stringFromDate:d];
}

NSString *PTToday(void) { return PTFormat([NSDate date], @"dd/MM/yyyy"); }
NSString *PTMonth(void) { return PTFormat([NSDate date], @"MM/yyyy"); }

NSString *PTMonthOffset(NSInteger months) {
    NSDate *d = [[NSCalendar currentCalendar] dateByAddingUnit:NSCalendarUnitMonth value:months toDate:[NSDate date] options:0];
    return PTFormat(d, @"MM/yyyy");
}

double PTNum(NSString *s) {
    NSCharacterSet *nonDigits = [[NSCharacterSet decimalDigitCharacterSet] invertedSet];
    return [[s ?: @"" componentsSeparatedByCharactersInSet:nonDigits] componentsJoinedByString:@""].doubleValue;
}

#pragma mark - Colors

static UIColor *PTHex(uint32_t v) {
    return [UIColor colorWithRed:((v >> 16) & 0xff) / 255.0 green:((v >> 8) & 0xff) / 255.0 blue:(v & 0xff) / 255.0 alpha:1];
}

static UIColor *PTDyn(uint32_t light, uint32_t dark) {
    UIColor *l = PTHex(light), *d = PTHex(dark);
    return [UIColor colorWithDynamicProvider:^UIColor *(UITraitCollection *t) {
        return t.userInterfaceStyle == UIUserInterfaceStyleDark ? d : l;
    }];
}

UIColor *PTTint(void)   { static UIColor *c; if (!c) c = PTDyn(0x0a8570, 0x30c2a5); return c; }
UIColor *PTDebtBG(void) { static UIColor *c; if (!c) c = PTDyn(0xfff1f0, 0x2a1514); return c; }
UIColor *PTHeadBG(void) { static UIColor *c; if (!c) c = PTDyn(0xeef4f2, 0x16302b); return c; }
UIColor *PTZebra(void)  { static UIColor *c; if (!c) c = PTDyn(0xf7f8fa, 0x252527); return c; }

UIColor *PTKindColor(NSInteger kind) {
    switch (kind) {
        case PTKindMeter: return UIColor.systemOrangeColor;
        case PTKindQty:   return UIColor.systemIndigoColor;
        default:          return PTTint();
    }
}

NSString *PTKindName(NSInteger kind) {
    switch (kind) {
        case PTKindMeter: return @"Theo chỉ số";
        case PTKindQty:   return @"Theo số lượng";
        default:          return @"Cố định";
    }
}

void PTApplyTheme(UIWindow *window) {
    NSInteger t = [NSUserDefaults.standardUserDefaults integerForKey:@"theme"];
    window.overrideUserInterfaceStyle = t == 1 ? UIUserInterfaceStyleLight
                                      : t == 2 ? UIUserInterfaceStyleDark
                                      : UIUserInterfaceStyleUnspecified;
}

#pragma mark - Dialogs

void PTPrompt(UIViewController *vc, NSString *title, NSString *msg,
              NSArray<NSArray *> *fields, void (^done)(NSArray<NSString *> *)) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    for (NSArray *f in fields) {
        [a addTextFieldWithConfigurationHandler:^(UITextField *t) {
            t.placeholder = f[0];
            t.text = f.count > 1 ? f[1] : nil;
            t.clearButtonMode = UITextFieldViewModeWhileEditing;
            NSInteger kind = f.count > 2 ? [f[2] integerValue] : 0;
            t.keyboardType = kind == 1 ? UIKeyboardTypeNumberPad
                           : kind == 2 ? UIKeyboardTypePhonePad
                           : UIKeyboardTypeDefault;
            if (kind == 0) t.autocapitalizationType = UITextAutocapitalizationTypeSentences;
        }];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    __weak UIAlertController *wa = a;
    [a addAction:[UIAlertAction actionWithTitle:@"Lưu" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
        NSMutableArray *vals = [NSMutableArray array];
        NSCharacterSet *ws = NSCharacterSet.whitespaceAndNewlineCharacterSet;
        for (UITextField *t in wa.textFields) [vals addObject:[t.text ?: @"" stringByTrimmingCharactersInSet:ws]];
        dispatch_async(dispatch_get_main_queue(), ^{ done(vals); });
    }]];
    [vc presentViewController:a animated:YES completion:nil];
}

void PTAlert(UIViewController *vc, NSString *title, NSString *msg) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:msg preferredStyle:UIAlertControllerStyleAlert];
    [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleCancel handler:nil]];
    [vc presentViewController:a animated:YES completion:nil];
}

void PTSheet(UIViewController *vc, NSString *title, UIView *source, NSArray<NSArray *> *items) {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:title message:nil preferredStyle:UIAlertControllerStyleActionSheet];
    for (NSArray *it in items) {
        void (^blk)(void) = it[2];
        [a addAction:[UIAlertAction actionWithTitle:it[0] style:[it[1] integerValue] handler:^(UIAlertAction *x) {
            dispatch_async(dispatch_get_main_queue(), blk);
        }]];
    }
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    UIView *src = source ?: vc.view;
    a.popoverPresentationController.sourceView = src;
    a.popoverPresentationController.sourceRect = src.bounds;
    [vc presentViewController:a animated:YES completion:nil];
}

void PTRefreshBadge(UIViewController *vc) {
    NSArray *items = vc.tabBarController.tabBar.items;
    if (items.count < 2) return;
    NSUInteger n = PTStore.shared.unpaidBills.count;
    ((UITabBarItem *)items[1]).badgeValue = n ? [NSString stringWithFormat:@"%lu", (unsigned long)n] : nil;
}
