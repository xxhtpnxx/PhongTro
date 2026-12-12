#import "PTControllers.h"

// A bill: ruled table of every charge, total, copy & paid actions
@implementation BillVC {
    NSMutableDictionary *_h, *_r, *_b;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house room:(NSMutableDictionary *)room bill:(NSMutableDictionary *)bill {
    if ((self = [super init])) { _h = house; _r = room; _b = bill; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemTrash
                                                                                           target:self action:@selector(deleteBill:)];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    BOOL paid = [_b[@"paid"] boolValue];
    self.title = [NSString stringWithFormat:@"Hoá đơn %@", _b[@"month"]];

    NSMutableArray *rows = [NSMutableArray arrayWithObject:[PTRow header:@[
        [PTCol t:@"Khoản"], [[[PTCol t:@"SL"] w:76] right],
        [[[PTCol t:@"Đơn giá"] w:86] right], [[[PTCol t:@"Thành tiền"] w:100] right]]]];
    for (NSDictionary *l in _b[@"lines"]) {
        NSString *note = [l[@"note"] length] ? l[@"note"] : nil;
        [rows addObject:[[PTRow cols:@[
            [[[PTCol t:l[@"name"]] b] s:note],
            [[[[PTCol t:l[@"qty"]] w:76] right] c:UIColor.secondaryLabelColor],
            [[[PTCol t:PTNumber([l[@"price"] doubleValue])] w:86] right],
            [[[PTCol t:PTNumber([l[@"amount"] doubleValue])] w:100] right],
        ]] h:note ? 56 : 46]];
    }
    [rows addObject:[[[PTRow cols:@[[PTCol t:@"Tổng cộng"], [[[PTCol t:PTMoney([_b[@"total"] doubleValue])] right] sz:17]]]
                      as:PTRowAccent] h:52]];

    NSString *who = [_r[@"tenantName"] length] ? _r[@"tenantName"] : @"(đã trả phòng)";
    NSString *head = [NSString stringWithFormat:@"%@ · %@ · %@", _r[@"name"], who, _h[@"name"]];

    PTRow *status = [PTRow field:@"Trạng thái"
                           value:paid ? [NSString stringWithFormat:@"Đã thu (tháng %@)", _b[@"paidMonth"]] : @"Chưa thanh toán"
                             tap:nil];
    status.cols[1].color = paid ? UIColor.systemGreenColor : UIColor.systemRedColor;
    status.cols[1].bold = YES;

    NSMutableDictionary *bill = _b, *room = _r, *house = _h;
    return @[
        [PTSection title:head rows:rows],
        [PTSection title:nil rows:@[status]],
        [PTSection title:nil rows:@[
            [PTRow button:@"Ảnh hoá đơn + mã QR chuyển khoản" color:PTTint() tap:^(UIView *src) {
                [ws.navigationController pushViewController:[[InvoiceVC alloc] initWithHouse:house room:room bill:bill] animated:YES];
            }],
            [PTRow button:@"Sao chép dạng chữ" color:PTTint() tap:^(UIView *src) {
                UIPasteboard.generalPasteboard.string = [s billText:bill room:room house:house];
                PTAlert(ws, @"Đã sao chép", @"Dán vào Zalo, Messenger hoặc tin nhắn để gửi cho người thuê.");
            }],
            [PTRow button:paid ? @"Đánh dấu chưa thu" : @"Đánh dấu đã thu tiền"
                    color:paid ? UIColor.secondaryLabelColor : UIColor.systemGreenColor tap:^(UIView *src) {
                [s setBill:bill paid:!paid];
                [ws reload];
            }],
        ]],
    ];
}

- (void)deleteBill:(UIBarButtonItem *)item {
    UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Xoá hoá đơn này?"
                                                               message:@"Chỉ số công tơ của phòng không bị đổi lại."
                                                        preferredStyle:UIAlertControllerStyleActionSheet];
    [a addAction:[UIAlertAction actionWithTitle:@"Xoá hoá đơn" style:UIAlertActionStyleDestructive handler:^(UIAlertAction *x) {
        [self->_r[@"bills"] removeObjectIdenticalTo:self->_b];
        [PTStore.shared save];
        [self.navigationController popViewControllerAnimated:YES];
    }]];
    [a addAction:[UIAlertAction actionWithTitle:@"Huỷ" style:UIAlertActionStyleCancel handler:nil]];
    a.popoverPresentationController.barButtonItem = item;
    [self presentViewController:a animated:YES completion:nil];
}

@end
