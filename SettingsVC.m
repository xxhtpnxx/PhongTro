#import "PTControllers.h"

// Tab 3: appearance, backup / restore
@implementation SettingsVC {
    UISegmentedControl *_theme;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Cài đặt";
    _theme = [[UISegmentedControl alloc] initWithItems:@[@"Tự động", @"Sáng", @"Tối"]];
    _theme.selectedSegmentIndex = [NSUserDefaults.standardUserDefaults integerForKey:@"theme"];
    [_theme addTarget:self action:@selector(themeChanged) forControlEvents:UIControlEventValueChanged];
}

- (void)themeChanged {
    [NSUserDefaults.standardUserDefaults setInteger:_theme.selectedSegmentIndex forKey:@"theme"];
    PTApplyTheme(self.view.window);
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    return @[
        [[PTSection title:@"Giao diện" rows:@[[PTRow control:_theme height:48 boxed:NO]]]
         foot:@"Tự động: đổi sáng/tối theo cài đặt của iPhone."],
        [[PTSection title:@"Dữ liệu" rows:@[
            [PTRow button:@"Sao chép bản sao lưu (JSON)" color:PTTint() tap:^(UIView *src) {
                UIPasteboard.generalPasteboard.string = [PTStore.shared exportJSON];
                PTAlert(ws, @"Đã sao chép", @"Toàn bộ dữ liệu đã nằm trong bộ nhớ tạm. Dán vào Ghi chú để cất giữ.");
            }],
            [PTRow button:@"Nhập dữ liệu từ bộ nhớ tạm" color:PTTint() tap:^(UIView *src) { [ws importData:src]; }],
            [PTRow button:@"Xoá hết, nạp lại dữ liệu mẫu" color:UIColor.systemRedColor tap:^(UIView *src) { [ws resetData:src]; }],
        ]] foot:@"Dữ liệu lưu trên máy tại /var/mobile/Library/Application Support/PhongTro.\n\nPhòng Trọ 2.0.0"],
    ];
}

- (void)importData:(UIView *)src {
    NSString *json = UIPasteboard.generalPasteboard.string;
    PTSheet(self, @"Thay toàn bộ dữ liệu hiện tại bằng bản sao lưu trong bộ nhớ tạm?", src, @[
        @[@"Nhập", @(UIAlertActionStyleDestructive), ^{
            BOOL ok = json.length && [PTStore.shared importJSON:json];
            PTAlert(self, ok ? @"Đã nhập dữ liệu" : @"Không nhập được",
                    ok ? nil : @"Bộ nhớ tạm không chứa bản sao lưu hợp lệ của Phòng Trọ.");
            [self reload];
        }]]);
}

- (void)resetData:(UIView *)src {
    PTSheet(self, @"Xoá toàn bộ nhà, phòng, hoá đơn và nạp lại 3 nhà mẫu?", src, @[
        @[@"Xoá và nạp dữ liệu mẫu", @(UIAlertActionStyleDestructive), ^{
            [PTStore.shared resetSample];
            [self reload];
        }]]);
}

@end
