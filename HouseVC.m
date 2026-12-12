#import "PTControllers.h"

// One house: switch between houses, overview, filter, table of rooms
@implementation HouseVC {
    NSMutableDictionary *_h;
    UISegmentedControl *_seg;
    UIScrollView *_chips;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house {
    if ((self = [super init])) _h = house;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.backButtonTitle = @"Phòng";
    UIBarButtonItem *add = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                        target:self action:@selector(addRoom)];
    UIBarButtonItem *svc = [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"list.bullet.rectangle"]
                                                            style:UIBarButtonItemStylePlain target:self action:@selector(openServices)];
    self.navigationItem.rightBarButtonItems = @[add, svc];

    _seg = [[UISegmentedControl alloc] initWithItems:@[@"Tất cả", @"Đang thuê", @"Trống", @"Còn nợ"]];
    _seg.selectedSegmentIndex = 0;
    [_seg addTarget:self action:@selector(reload) forControlEvents:UIControlEventValueChanged];

    _chips = [UIScrollView new];
    _chips.showsHorizontalScrollIndicator = NO;
}

- (void)buildChips {
    for (UIView *v in _chips.subviews) [v removeFromSuperview];
    NSArray *houses = PTStore.shared.houses;
    CGFloat x = 0;
    UIColor *line = [UIColor.opaqueSeparatorColor resolvedColorWithTraitCollection:self.traitCollection];
    for (NSUInteger i = 0; i < houses.count; i++) {
        NSDictionary *h = houses[i];
        BOOL on = h == _h;
        NSString *t = h[@"name"];
        if ([t hasPrefix:@"Nhà "] && t.length > 4) t = [t substringFromIndex:4];
        UIButton *b = [UIButton buttonWithType:UIButtonTypeCustom];
        [b setTitle:t forState:UIControlStateNormal];
        b.titleLabel.font = [UIFont systemFontOfSize:15 weight:on ? UIFontWeightSemibold : UIFontWeightRegular];
        [b setTitleColor:on ? UIColor.whiteColor : UIColor.labelColor forState:UIControlStateNormal];
        b.backgroundColor = on ? PTTint() : UIColor.secondarySystemGroupedBackgroundColor;
        b.layer.cornerRadius = 10;
        b.layer.borderWidth = on ? 0 : 1.0 / UIScreen.mainScreen.scale;
        b.layer.borderColor = line.CGColor;
        b.contentEdgeInsets = UIEdgeInsetsMake(0, 14, 0, 14);
        [b sizeToFit];
        b.frame = CGRectMake(x, 4, b.bounds.size.width, 36);
        b.tag = (NSInteger)i;
        [b addTarget:self action:@selector(chipTap:) forControlEvents:UIControlEventTouchUpInside];
        [_chips addSubview:b];
        x += b.bounds.size.width + 8;
    }
    _chips.contentSize = CGSizeMake(x, 44);
}

- (void)chipTap:(UIButton *)b {
    NSArray *houses = PTStore.shared.houses;
    if (b.tag >= (NSInteger)houses.count) return;
    _h = houses[b.tag];
    [self reload];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    self.title = _h[@"name"];
    NSMutableDictionary *curHouse = _h;
    NSArray *rooms = _h[@"rooms"];
    NSMutableArray *secs = [NSMutableArray array];

    if (s.houses.count > 1) {
        [self buildChips];
        [secs addObject:[PTSection title:nil rows:@[[PTRow control:_chips height:52 boxed:NO]]]];
    }

    double debt = [s debtOfHouse:_h];
    PTCol *debtCol = [[PTCol t:PTNumber(debt)] cap:@"Công nợ"];
    debtCol.color = debt > 0 ? UIColor.systemRedColor : UIColor.systemGreenColor;
    PTRow *overview = [[PTRow cols:@[
        [[PTCol t:[NSString stringWithFormat:@"%ld/%lu phòng", (long)[s rentedCount:_h], (unsigned long)rooms.count]] cap:@"Đang thuê"],
        [[PTCol t:PTNumber([s rentOfHouse:_h])] cap:@"Thu/tháng"],
        debtCol,
    ]] h:66];
    [secs addObject:[PTSection title:[_h[@"address"] length] ? _h[@"address"] : @"Tổng quan" rows:@[overview]]];
    [secs addObject:[PTSection title:nil rows:@[[PTRow control:_seg height:48 boxed:NO]]]];

    NSMutableArray *rows = [NSMutableArray arrayWithObject:[PTRow header:@[
        [[PTCol t:@"Phòng"] w:74], [PTCol t:@"Người thuê"],
        [[[PTCol t:@"Giá"] w:74] right], [[[PTCol t:@"Trạng thái"] w:108] right]]]];

    NSInteger f = _seg.selectedSegmentIndex;
    for (NSMutableDictionary *r in rooms) {
        BOOL rented = [s isRented:r];
        double d = [s debtOfRoom:r];
        if ((f == 1 && !rented) || (f == 2 && rented) || (f == 3 && d <= 0)) continue;

        PTCol *who = rented ? [PTCol t:r[@"tenantName"]] : [[PTCol t:@"Phòng trống"] c:UIColor.secondaryLabelColor];
        PTCol *status;
        if (d > 0)                         status = [[PTCol t:[@"Nợ " stringByAppendingString:PTK(d)]] pill:UIColor.systemRedColor];
        else if (!rented)                  status = [[PTCol t:@"Trống"] pill:UIColor.systemGrayColor];
        else if ([r[@"bills"] count] == 0) status = [[PTCol t:@"Chưa tính"] pill:UIColor.systemOrangeColor];
        else                               status = [[PTCol t:@"Đã đóng"] pill:UIColor.systemGreenColor];

        PTRow *row = [PTRow cols:@[[[[PTCol t:r[@"name"]] w:74] tag:PTTint()], who,
                                   [[[PTCol t:PTK([r[@"price"] doubleValue])] w:74] right],
                                   [[status w:108] right]]];
        NSMutableDictionary *house = _h;
        [row onTap:^(UIView *src) {
            [ws.navigationController pushViewController:[[RoomVC alloc] initWithHouse:house room:r] animated:YES];
        }];
        [row onDelete:^{ [ws confirmDeleteRoom:r]; }];
        [rows addObject:row];
    }
    if (rows.count == 1) {
        [rows addObject:[PTRow note:rooms.count ? @"Không có phòng nào khớp bộ lọc." : @"Chưa có phòng. Bấm + để thêm phòng."]];
    } else {
        PTCol *td = [[[PTCol t:debt > 0 ? PTK(debt) : @"0"] w:108] right];
        td.color = debt > 0 ? UIColor.systemRedColor : UIColor.systemGreenColor;
        [rows addObject:[[[PTRow cols:@[
            [[PTCol t:@"Tổng"] w:74],
            [PTCol t:[NSString stringWithFormat:@"%ld/%lu thuê", (long)[s rentedCount:_h], (unsigned long)rooms.count]],
            [[[PTCol t:PTK([s rentOfHouse:_h])] w:74] right], td]] as:PTRowTotal] h:48]];
    }

    [secs addObject:[[PTSection title:[NSString stringWithFormat:@"Danh sách phòng (%lu)", (unsigned long)rooms.count] rows:rows]
                     foot:@"Vuốt sang trái để xoá phòng."]];

    [secs addObject:[PTSection title:@"Nhà này" rows:@[
        [PTRow button:[NSString stringWithFormat:@"⚡ Ghi điện nước cả nhà · tháng %@", PTMonth()] color:PTTint()
                  tap:^(UIView *src) { [ws.navigationController pushViewController:[[MeterVC alloc] initWithHouse:curHouse] animated:YES]; }],
        [PTRow button:[NSString stringWithFormat:@"Dịch vụ & đơn giá (%lu)", (unsigned long)[_h[@"services"] count]]
                color:PTTint() tap:^(UIView *src) { [ws openServices]; }],
        [PTRow button:@"Sửa tên / địa chỉ nhà" color:PTTint() tap:^(UIView *src) { [ws editHouse]; }],
    ]]];
    return secs;
}

- (void)openServices {
    [self.navigationController pushViewController:[[ServicesVC alloc] initWithHouse:_h] animated:YES];
}

- (void)addRoom {
    NSString *guess = [NSString stringWithFormat:@"P%lu", (unsigned long)[_h[@"rooms"] count] + 101];
    PTPrompt(self, @"Thêm phòng", [NSString stringWithFormat:@"Vào %@. Dịch vụ tự thêm sẽ được bật sẵn.", _h[@"name"]],
             @[@[@"Tên phòng", guess], @[@"Giá thuê (đ/tháng)", @"", @1]], ^(NSArray<NSString *> *v) {
        if (!v[0].length) return;
        NSMutableDictionary *r = [PTStore.shared addRoomTo:self->_h name:v[0] price:PTNum(v[1])];
        [PTStore.shared save];
        [self.navigationController pushViewController:[[RoomVC alloc] initWithHouse:self->_h room:r] animated:YES];
    });
}

- (void)editHouse {
    PTPrompt(self, @"Sửa nhà", nil, @[@[@"Tên nhà", _h[@"name"]], @[@"Địa chỉ / khu vực", _h[@"address"] ?: @""]],
             ^(NSArray<NSString *> *v) {
        if (v[0].length) self->_h[@"name"] = v[0];
        self->_h[@"address"] = v[1];
        [PTStore.shared save];
        [self reload];
    });
}

- (void)confirmDeleteRoom:(NSMutableDictionary *)r {
    NSString *msg = [NSString stringWithFormat:@"Xoá phòng %@ và các hoá đơn của phòng?", r[@"name"]];
    PTSheet(self, msg, self.view, @[@[@"Xoá phòng", @(UIAlertActionStyleDestructive), ^{
        [self->_h[@"rooms"] removeObjectIdenticalTo:r];
        [PTStore.shared save];
        [self reload];
    }]]);
}

@end
