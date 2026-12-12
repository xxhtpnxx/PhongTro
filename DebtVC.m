#import "PTControllers.h"

// Tab 2: every unpaid bill across all houses
@implementation DebtVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Công nợ";
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    NSArray *items = s.unpaidBills;
    double total = 0;
    for (NSDictionary *it in items) total += [it[@"bill"][@"total"] doubleValue];

    PTCol *debt = [[PTCol t:PTMoney(total)] cap:@"Tổng còn nợ"];
    debt.color = total > 0 ? UIColor.systemRedColor : UIColor.systemGreenColor;
    PTCol *got = [[PTCol t:PTMoney([s collectedThisMonth])] cap:[NSString stringWithFormat:@"Đã thu tháng %@", PTMonth()]];
    got.color = UIColor.systemGreenColor;

    NSMutableArray *rows = [NSMutableArray arrayWithObject:[PTRow header:@[
        [PTCol t:@"Phòng"], [[PTCol t:@"Tháng"] w:84], [[[PTCol t:@"Còn nợ"] w:110] right]]]];
    for (NSDictionary *it in items) {
        NSMutableDictionary *h = it[@"house"], *r = it[@"room"], *b = it[@"bill"];
        NSString *who = [r[@"tenantName"] length] ? r[@"tenantName"] : @"(đã trả phòng)";
        PTRow *row = [[[PTRow cols:@[
            [[[PTCol t:[NSString stringWithFormat:@"%@ · %@", r[@"name"], who]] b] s:h[@"name"]],
            [[PTCol t:b[@"month"]] w:84],
            [[[[[PTCol t:PTNumber([b[@"total"] doubleValue])] w:110] right] b] c:UIColor.systemRedColor],
        ]] as:PTRowDebt] h:58];
        [row onTap:^(UIView *src) { [ws actionsForHouse:h room:r bill:b src:src]; }];
        [rows addObject:row];
    }
    if (rows.count == 1) [rows addObject:[PTRow note:@"Không còn khoản nợ nào."]];

    return @[
        [PTSection title:@"Tổng hợp tất cả các nhà" rows:@[[[PTRow cols:@[debt, got]] h:66]]],
        [[PTSection title:[NSString stringWithFormat:@"Chưa thanh toán (%lu)", (unsigned long)items.count] rows:rows]
         foot:items.count ? @"Chạm vào một khoản để đánh dấu đã thu, mở hoá đơn hoặc sao chép tin nhắc nợ." : nil],
    ];
}

- (void)actionsForHouse:(NSMutableDictionary *)h room:(NSMutableDictionary *)r bill:(NSMutableDictionary *)b src:(UIView *)src {
    PTStore *s = PTStore.shared;
    NSString *money = PTMoney([b[@"total"] doubleValue]);
    PTSheet(self, [NSString stringWithFormat:@"%@ · %@ · tháng %@ · %@", h[@"name"], r[@"name"], b[@"month"], money], src, @[
        @[@"Đánh dấu đã thu tiền", @(UIAlertActionStyleDefault), ^{
            [s setBill:b paid:YES];
            [self reload];
        }],
        @[@"Mở hoá đơn", @(UIAlertActionStyleDefault), ^{
            [self.navigationController pushViewController:[[BillVC alloc] initWithHouse:h room:r bill:b] animated:YES];
        }],
        @[@"Sao chép tin nhắc nợ", @(UIAlertActionStyleDefault), ^{
            NSString *name = [r[@"tenantName"] length] ? r[@"tenantName"] : @"anh/chị";
            UIPasteboard.generalPasteboard.string = [NSString stringWithFormat:
                @"Chào %@, phòng %@ còn tiền tháng %@ chưa thanh toán: %@. Anh/chị vui lòng thanh toán sớm giúp em nhé. Cảm ơn!\n\n%@",
                name, r[@"name"], b[@"month"], money, [s billText:b room:r house:h]];
            PTAlert(self, @"Đã sao chép", @"Dán vào Zalo, Messenger hoặc tin nhắn để gửi.");
        }],
    ]);
}

@end
