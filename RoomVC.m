#import "PTControllers.h"

// One room: info, tenant, services in use, billing, bill history
@implementation RoomVC {
    NSMutableDictionary *_h, *_r;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house room:(NSMutableDictionary *)room {
    if ((self = [super init])) { _h = house; _r = room; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
}

- (void)saveAndReload {
    [PTStore.shared save];
    [self reload];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    BOOL rented = [s isRented:_r];
    self.title = [NSString stringWithFormat:@"%@ · %@", _r[@"name"], _h[@"name"]];
    NSMutableArray *secs = [NSMutableArray array];

    // Room
    [secs addObject:[PTSection title:@"Phòng" rows:@[
        [PTRow field:@"Tên phòng" value:_r[@"name"] tap:^(UIView *src) { [ws editField:@"name" title:@"Tên phòng" number:NO]; }],
        [PTRow field:@"Giá thuê" value:PTMoney([_r[@"price"] doubleValue]) tap:^(UIView *src) { [ws editField:@"price" title:@"Giá thuê (đ/tháng)" number:YES]; }],
        [PTRow field:@"Tiền cọc" value:PTMoney([_r[@"deposit"] doubleValue]) tap:^(UIView *src) { [ws editField:@"deposit" title:@"Tiền cọc (đ)" number:YES]; }],
    ]]];

    // Tenant
    NSMutableArray *tenant = [NSMutableArray array];
    if (rented) {
        [tenant addObject:[PTRow field:@"Họ tên" value:_r[@"tenantName"] tap:^(UIView *src) { [ws editTenant]; }]];
        PTRow *phone = [PTRow field:@"Số điện thoại" value:[_r[@"tenantPhone"] length] ? _r[@"tenantPhone"] : @"—"
                                tap:^(UIView *src) { [ws phoneActions:src]; }];
        if ([_r[@"tenantPhone"] length]) phone.cols[1].color = PTTint();
        [tenant addObject:phone];
        [tenant addObject:[PTRow field:@"Ngày vào ở" value:[_r[@"tenantStart"] length] ? _r[@"tenantStart"] : @"—"
                                   tap:^(UIView *src) { [ws editTenant]; }]];
        [tenant addObject:[PTRow button:@"Trả phòng" color:UIColor.systemRedColor tap:^(UIView *src) { [ws checkOut:src]; }]];
    } else {
        [tenant addObject:[PTRow button:@"+ Thêm người thuê" color:PTTint() tap:^(UIView *src) { [ws editTenant]; }]];
    }
    [secs addObject:[PTSection title:@"Người thuê" rows:tenant]];

    // Services
    NSMutableArray *svc = [NSMutableArray arrayWithObject:[PTRow header:@[
        [PTCol t:@"Dịch vụ"], [[[PTCol t:@"Sử dụng"] w:108] right], [[[PTCol t:@"Đơn giá"] w:98] right]]]];
    for (NSMutableDictionary *sv in _h[@"services"]) {
        NSInteger k = [sv[@"kind"] integerValue];
        double use = [s useOf:sv room:_r];
        NSString *usage;
        if (use <= 0) usage = @"Không dùng";
        else if (k == PTKindMeter) usage = [NSString stringWithFormat:@"Số %@", PTQty([s meterOf:sv room:_r])];
        else if (k == PTKindFixed) usage = @"Có dùng";
        else usage = [NSString stringWithFormat:@"%@ %@", PTQty(use), sv[@"unit"]];
        PTCol *u = [[[PTCol t:usage] w:108] right];
        u.color = use > 0 ? nil : UIColor.tertiaryLabelColor;
        [svc addObject:[[[PTRow cols:@[
            [[[PTCol t:sv[@"name"]] b] s:PTKindName(k)],
            u,
            [[[[PTCol t:PTNumber([sv[@"price"] doubleValue])] w:98] right] s:[@"/" stringByAppendingString:sv[@"unit"] ?: @""]],
        ]] h:56] onTap:^(UIView *src) { [ws serviceTap:sv src:src]; }]];
    }
    if (svc.count == 1) [svc addObject:[PTRow note:@"Nhà này chưa có dịch vụ nào."]];
    [secs addObject:[[PTSection title:@"Dịch vụ phòng này dùng" rows:svc]
                     foot:@"Chạm vào dịch vụ để bật/tắt, sửa số lượng hoặc chỉ số công tơ."]];

    // Billing
    PTRow *bill = rented
        ? [PTRow button:[NSString stringWithFormat:@"Tính tiền tháng %@", PTMonth()] color:PTTint() tap:^(UIView *src) { [ws makeBill]; }]
        : [PTRow note:@"Thêm người thuê để tính tiền."];
    [secs addObject:[PTSection title:nil rows:@[bill]]];

    // Bill history
    NSMutableArray *bills = [NSMutableArray arrayWithObject:[PTRow header:@[
        [[PTCol t:@"Tháng"] w:92], [[PTCol t:@"Tổng cộng"] right], [[[PTCol t:@"Trạng thái"] w:108] center]]]];
    NSMutableDictionary *house = _h, *room = _r;
    for (NSMutableDictionary *b in _r[@"bills"]) {
        BOOL paid = [b[@"paid"] boolValue];
        PTCol *st = [[[[PTCol t:paid ? @"Đã thu" : @"Còn nợ"] w:108] center] b];
        st.color = paid ? UIColor.systemGreenColor : UIColor.systemRedColor;
        PTRow *row = [[PTRow cols:@[[[[PTCol t:b[@"month"]] w:92] b], [[PTCol t:PTMoney([b[@"total"] doubleValue])] right], st]]
                      onTap:^(UIView *src) {
            [ws.navigationController pushViewController:[[BillVC alloc] initWithHouse:house room:room bill:b] animated:YES];
        }];
        if (!paid) [row as:PTRowDebt];
        [bills addObject:row];
    }
    if (bills.count == 1) [bills addObject:[PTRow note:@"Chưa có hoá đơn."]];
    [secs addObject:[PTSection title:@"Hoá đơn" rows:bills]];
    return secs;
}

#pragma mark - Actions

- (void)editField:(NSString *)key title:(NSString *)title number:(BOOL)number {
    NSString *cur = number ? [NSString stringWithFormat:@"%.0f", [_r[key] doubleValue]] : _r[key];
    PTPrompt(self, title, nil, @[@[title, cur ?: @"", @(number ? 1 : 0)]], ^(NSArray<NSString *> *v) {
        if (number) self->_r[key] = @(PTNum(v[0]));
        else if (v[0].length) self->_r[key] = v[0];
        [self saveAndReload];
    });
}

- (void)editTenant {
    BOOL rented = [PTStore.shared isRented:_r];
    NSString *start = [_r[@"tenantStart"] length] ? _r[@"tenantStart"] : PTToday();
    PTPrompt(self, rented ? @"Sửa người thuê" : @"Thêm người thuê", nil,
             @[@[@"Họ tên", _r[@"tenantName"] ?: @""], @[@"Số điện thoại", _r[@"tenantPhone"] ?: @"", @2],
               @[@"Ngày vào ở (dd/MM/yyyy)", start]], ^(NSArray<NSString *> *v) {
        if (!v[0].length) return;
        self->_r[@"tenantName"] = v[0];
        self->_r[@"tenantPhone"] = v[1];
        self->_r[@"tenantStart"] = v[2];
        [self saveAndReload];
    });
}

- (void)checkOut:(UIView *)src {
    NSString *t = [NSString stringWithFormat:@"%@ trả phòng? Thông tin người thuê sẽ được xoá, hoá đơn cũ vẫn giữ lại.", _r[@"tenantName"]];
    PTSheet(self, t, src, @[@[@"Xác nhận trả phòng", @(UIAlertActionStyleDestructive), ^{
        self->_r[@"tenantName"] = @"";
        self->_r[@"tenantPhone"] = @"";
        self->_r[@"tenantStart"] = @"";
        [self saveAndReload];
    }]]);
}

- (void)phoneActions:(UIView *)src {
    NSString *phone = _r[@"tenantPhone"];
    if (!phone.length) { [self editTenant]; return; }
    PTSheet(self, phone, src, @[
        @[[NSString stringWithFormat:@"Gọi %@", phone], @(UIAlertActionStyleDefault), ^{
            NSString *digits = [[phone componentsSeparatedByCharactersInSet:NSCharacterSet.decimalDigitCharacterSet.invertedSet] componentsJoinedByString:@""];
            NSURL *url = [NSURL URLWithString:[@"tel:" stringByAppendingString:digits]];
            if (url) [UIApplication.sharedApplication openURL:url options:@{} completionHandler:nil];
        }],
        @[@"Sao chép số", @(UIAlertActionStyleDefault), ^{ UIPasteboard.generalPasteboard.string = phone; }],
        @[@"Sửa thông tin", @(UIAlertActionStyleDefault), ^{ [self editTenant]; }],
    ]);
}

- (void)serviceTap:(NSMutableDictionary *)sv src:(UIView *)src {
    PTStore *s = PTStore.shared;
    NSInteger k = [sv[@"kind"] integerValue];
    double use = [s useOf:sv room:_r];
    BOOL on = use > 0;
    NSString *sid = sv[@"id"];
    NSMutableArray *items = [NSMutableArray array];

    if (k == PTKindMeter && on) {
        [items addObject:@[@"Sửa chỉ số hiện tại", @(UIAlertActionStyleDefault), ^{
            NSString *cur = [NSString stringWithFormat:@"%.0f", [s meterOf:sv room:self->_r]];
            PTPrompt(self, [NSString stringWithFormat:@"Chỉ số %@ hiện tại", sv[@"name"]],
                     @"Dùng khi mới nhận phòng hoặc thay công tơ.", @[@[sv[@"unit"] ?: @"", cur, @1]], ^(NSArray<NSString *> *v) {
                self->_r[@"meter"][sid] = @(PTNum(v[0]));
                [self saveAndReload];
            });
        }]];
    }
    if (k == PTKindQty) {
        [items addObject:@[[NSString stringWithFormat:@"Sửa số %@", sv[@"unit"]], @(UIAlertActionStyleDefault), ^{
            PTPrompt(self, sv[@"name"], @"Nhập 0 nếu phòng không dùng.",
                     @[@[[NSString stringWithFormat:@"Số %@", sv[@"unit"]], [NSString stringWithFormat:@"%.0f", use], @1]],
                     ^(NSArray<NSString *> *v) {
                double q = PTNum(v[0]);
                if (q <= 0) [s setUse:sv room:self->_r on:NO];
                else self->_r[@"use"][sid] = @(q);
                [self saveAndReload];
            });
        }]];
    }
    [items addObject:@[on ? @"Không dùng dịch vụ này" : @"Dùng dịch vụ này",
                       @(on ? UIAlertActionStyleDestructive : UIAlertActionStyleDefault), ^{
        [s setUse:sv room:self->_r on:!on];
        [self saveAndReload];
    }]];
    PTSheet(self, [NSString stringWithFormat:@"%@ · %@ %@/%@", sv[@"name"], PTKindName(k), PTNumber([sv[@"price"] doubleValue]), sv[@"unit"]],
            src, items);
}

- (void)makeBill {
    PTStore *s = PTStore.shared;
    NSMutableArray *meters = [NSMutableArray array];
    NSMutableArray *fields = [NSMutableArray array];
    for (NSDictionary *sv in _h[@"services"]) {
        if ([sv[@"kind"] integerValue] != PTKindMeter || [s useOf:sv room:_r] <= 0) continue;
        [meters addObject:sv];
        [fields addObject:@[[NSString stringWithFormat:@"%@ mới (cũ: %@ %@)", sv[@"name"], PTQty([s meterOf:sv room:_r]), sv[@"unit"]], @"", @1]];
    }
    [fields addObject:@[@"Phụ phí khác (đ) - bỏ trống nếu không có", @"", @1]];

    NSString *already = nil;
    for (NSDictionary *b in _r[@"bills"])
        if ([b[@"month"] isEqualToString:PTMonth()]) already = @"Lưu ý: tháng này đã có hoá đơn, sẽ tạo thêm một hoá đơn nữa.";
    NSString *msg = already ?: (meters.count ? @"Nhập chỉ số mới trên công tơ. Để trống = giữ nguyên." : nil);

    PTPrompt(self, [NSString stringWithFormat:@"Tính tiền tháng %@", PTMonth()], msg, fields, ^(NSArray<NSString *> *v) {
        NSMutableDictionary *readings = [NSMutableDictionary dictionary];
        for (NSUInteger i = 0; i < meters.count; i++) {
            NSDictionary *sv = meters[i];
            double old = [s meterOf:sv room:self->_r];
            double now = v[i].length ? PTNum(v[i]) : old;
            if (now < old) {
                PTAlert(self, @"Chỉ số không hợp lệ",
                        [NSString stringWithFormat:@"Số %@ mới (%@) nhỏ hơn số cũ (%@).", sv[@"name"], PTQty(now), PTQty(old)]);
                return;
            }
            readings[sv[@"id"]] = @(now);
        }
        NSMutableDictionary *b = [s makeBillForRoom:self->_r house:self->_h readings:readings other:PTNum(v.lastObject)];
        [self.navigationController pushViewController:[[BillVC alloc] initWithHouse:self->_h room:self->_r bill:b] animated:YES];
    });
}

@end
