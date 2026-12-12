#import "PTControllers.h"

// Tab 1: all houses with totals
@implementation HousesVC

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Nhà trọ của tôi";
    self.navigationItem.backButtonTitle = @"Nhà trọ";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self action:@selector(addHouse)];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    NSInteger rooms = 0, rented = 0;
    double rent = 0, debt = 0;
    for (NSDictionary *h in s.houses) {
        rooms += (NSInteger)[h[@"rooms"] count];
        rented += [s rentedCount:h];
        rent += [s rentOfHouse:h];
        debt += [s debtOfHouse:h];
    }

    PTRow *overview = [[PTRow cols:@[
        [[PTCol t:[NSString stringWithFormat:@"%lu nhà", (unsigned long)s.houses.count]] cap:@"Số nhà"],
        [[PTCol t:[NSString stringWithFormat:@"%ld/%ld", (long)rented, (long)rooms]] cap:@"Đang thuê"],
        [[PTCol t:PTNumber(rent)] cap:@"Thu/tháng"],
    ]] h:66];

    NSMutableArray *rows = [NSMutableArray arrayWithObject:[PTRow header:@[
        [PTCol t:@"Nhà"], [[[PTCol t:@"Phòng"] w:58] right],
        [[[PTCol t:@"Thu/tháng"] w:104] right], [[[PTCol t:@"Công nợ"] w:98] right]]]];

    for (NSMutableDictionary *h in s.houses) {
        double d = [s debtOfHouse:h];
        NSUInteger count = [h[@"rooms"] count];
        NSString *sub = [h[@"address"] length]
            ? [NSString stringWithFormat:@"%lu phòng · %@", (unsigned long)count, h[@"address"]]
            : [NSString stringWithFormat:@"%lu phòng", (unsigned long)count];
        PTCol *debtCol = d > 0 ? [[[[PTCol t:[@"Nợ " stringByAppendingString:PTK(d)]] w:98] right] pill:UIColor.systemRedColor]
                               : [[[[PTCol t:@"Đủ"] w:98] right] pill:UIColor.systemGreenColor];

        PTRow *r = [[PTRow cols:@[
            [[[PTCol t:h[@"name"]] b] s:sub],
            [[[PTCol t:[NSString stringWithFormat:@"%ld/%lu", (long)[s rentedCount:h], (unsigned long)count]] w:58] right],
            [[[PTCol t:PTK([s rentOfHouse:h])] w:104] right],
            debtCol,
        ]] h:64];
        [r onTap:^(UIView *src) {
            [ws.navigationController pushViewController:[[HouseVC alloc] initWithHouse:h] animated:YES];
        }];
        [r onDelete:^{ [ws confirmDelete:h]; }];
        [rows addObject:r];
    }

    if (s.houses.count == 0) {
        [rows addObject:[PTRow note:@"Chưa có nhà nào. Bấm + để thêm nhà."]];
    } else {
        PTCol *total = [[[PTCol t:PTK(debt)] w:98] right];
        total.color = debt > 0 ? UIColor.systemRedColor : UIColor.systemGreenColor;
        [rows addObject:[[[PTRow cols:@[
            [PTCol t:@"Tổng"],
            [[[PTCol t:[NSString stringWithFormat:@"%ld/%ld", (long)rented, (long)rooms]] w:58] right],
            [[[PTCol t:PTK(rent)] w:104] right],
            total,
        ]] as:PTRowTotal] h:48]];
    }

    return @[
        [PTSection title:@"Tổng quan tất cả các nhà" rows:@[overview]],
        [[PTSection title:@"Danh sách nhà" rows:rows] foot:@"Chạm vào một nhà để xem phòng. Vuốt sang trái để xoá."],
        [PTSection title:nil rows:@[[PTRow button:@"+ Thêm nhà mới" color:PTTint() tap:^(UIView *src) { [ws addHouse]; }]]],
    ];
}

- (void)addHouse {
    PTPrompt(self, @"Thêm nhà", @"Nhà mới có sẵn dịch vụ điện, nước, rác, wifi, gửi xe. Bạn sửa được sau.",
             @[@[@"Tên nhà (VD: Nhà Quận 7)", @""], @[@"Địa chỉ / khu vực", @""]], ^(NSArray<NSString *> *v) {
        if (!v[0].length) return;
        NSMutableDictionary *h = [PTStore.shared newHouse:v[0] address:v[1]];
        [self.navigationController pushViewController:[[HouseVC alloc] initWithHouse:h] animated:YES];
    });
}

- (void)confirmDelete:(NSMutableDictionary *)h {
    NSString *msg = [NSString stringWithFormat:@"Xoá %@ cùng %lu phòng và toàn bộ hoá đơn? Không thể hoàn tác.",
                     h[@"name"], (unsigned long)[h[@"rooms"] count]];
    PTSheet(self, msg, self.view, @[@[@"Xoá nhà", @(UIAlertActionStyleDestructive), ^{
        [PTStore.shared.houses removeObjectIdenticalTo:h];
        [PTStore.shared save];
        [self reload];
    }]]);
}

@end
