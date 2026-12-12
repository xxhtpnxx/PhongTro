#import "PTControllers.h"
#import "PTInvoice.h"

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
    NSString *bank = PTBankName().length ? PTBankName() : @"Chọn ngân hàng";
    NSString *acc = PTBankAccount().length ? PTBankAccount() : @"Chưa nhập";
    NSString *owner = PTBankOwner().length ? PTBankOwner() : @"Chưa nhập";
    return @[
        [[PTSection title:@"Giao diện" rows:@[[PTRow control:_theme height:48 boxed:NO]]]
         foot:@"Tự động: đổi sáng/tối theo cài đặt của iPhone."],
        [[PTSection title:@"Tài khoản nhận tiền (mã QR trên hoá đơn)" rows:@[
            [PTRow field:@"Ngân hàng" value:bank tap:^(UIView *src) { [ws pickBank:src]; }],
            [PTRow field:@"Số tài khoản" value:acc tap:^(UIView *src) {
                [ws editDefault:@"bankAcc" title:@"Số tài khoản" kind:1 transform:nil];
            }],
            [PTRow field:@"Chủ tài khoản" value:owner tap:^(UIView *src) {
                [ws editDefault:@"bankOwner" title:@"Tên chủ tài khoản" kind:0 transform:^NSString *(NSString *v) {
                    return PTAscii(v).uppercaseString;
                }];
            }],
            [PTRow field:@"Hạn đóng tiền" value:[NSString stringWithFormat:@"Ngày %ld tháng sau", (long)PTDueDay()] tap:^(UIView *src) {
                [ws editDefault:@"dueDay" title:@"Hạn đóng: ngày mấy của tháng sau? (1–28)" kind:1 transform:nil];
            }],
        ]] foot:@"Mã QR theo chuẩn VietQR, quét bằng app ngân hàng nào cũng được; số tiền và nội dung (VD: P102 T12) tự điền. Lần đầu nên thử quét chuyển một khoản nhỏ để kiểm tra."],
        [[PTSection title:@"Dữ liệu" rows:@[
            [PTRow button:@"Sao chép bản sao lưu (JSON)" color:PTTint() tap:^(UIView *src) {
                UIPasteboard.generalPasteboard.string = [PTStore.shared exportJSON];
                PTAlert(ws, @"Đã sao chép", @"Toàn bộ dữ liệu đã nằm trong bộ nhớ tạm. Dán vào Ghi chú để cất giữ.");
            }],
            [PTRow button:@"Nhập dữ liệu từ bộ nhớ tạm" color:PTTint() tap:^(UIView *src) { [ws importData:src]; }],
            [PTRow button:@"Xoá hết, nạp lại dữ liệu mẫu" color:UIColor.systemRedColor tap:^(UIView *src) { [ws resetData:src]; }],
        ]] foot:@"Dữ liệu lưu trên máy tại /var/mobile/Library/Application Support/PhongTro.\n\nPhòng Trọ 2.2.1"],
    ];
}

- (void)pickBank:(UIView *)src {
    NSMutableArray *items = [NSMutableArray array];
    for (NSArray *b in PTBanks())
        [items addObject:@[b[0], @(UIAlertActionStyleDefault), ^{
            [NSUserDefaults.standardUserDefaults setObject:b[0] forKey:@"bankName"];
            [NSUserDefaults.standardUserDefaults setObject:b[1] forKey:@"bankBin"];
            [self reload];
        }]];
    PTSheet(self, @"Chọn ngân hàng nhận tiền", src, items);
}

- (void)editDefault:(NSString *)key title:(NSString *)title kind:(NSInteger)kind transform:(NSString *(^)(NSString *))transform {
    NSUserDefaults *d = NSUserDefaults.standardUserDefaults;
    NSString *cur = [key isEqualToString:@"dueDay"] ? @(PTDueDay()).stringValue : ([d stringForKey:key] ?: @"");
    PTPrompt(self, title, nil, @[@[title, cur, @(kind)]], ^(NSArray<NSString *> *v) {
        NSString *val = v[0];
        if ([key isEqualToString:@"dueDay"]) {
            NSInteger day = (NSInteger)PTNum(val);
            [d setInteger:MIN(MAX(day, 1), 28) forKey:key];
        } else {
            if (kind == 1) val = [[val componentsSeparatedByCharactersInSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet] componentsJoinedByString:@""];
            if (transform) val = transform(val);
            [d setObject:val forKey:key];
        }
        [self reload];
    });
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
