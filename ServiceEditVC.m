#import "PTControllers.h"

// Add or edit a service: name, price, unit, how it is charged, auto-add
@implementation ServiceEditVC {
    NSMutableDictionary *_h, *_orig, *_s;
    UISegmentedControl *_kind;
    UISwitch *_auto;
    UIStackView *_autoRow;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house service:(NSMutableDictionary *)service {
    if ((self = [super init])) {
        _h = house;
        _orig = service;
        _s = service ? [service mutableCopy]
                     : [PTStore.shared newService:@"" kind:PTKindFixed price:0 unit:@"phòng" autoAdd:YES defQty:1];
    }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.title = _orig ? @"Sửa dịch vụ" : @"Thêm dịch vụ";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Lưu" style:UIBarButtonItemStyleDone
                                                                             target:self action:@selector(save)];

    _kind = [[UISegmentedControl alloc] initWithItems:@[@"Theo chỉ số", @"Cố định", @"Theo số lượng"]];
    _kind.selectedSegmentIndex = [_s[@"kind"] integerValue];
    [_kind addTarget:self action:@selector(kindChanged) forControlEvents:UIControlEventValueChanged];

    UILabel *l = [UILabel new];
    l.text = @"Tự thêm vào phòng mới";
    l.font = [UIFont systemFontOfSize:16];
    _auto = [UISwitch new];
    _auto.on = [_s[@"auto"] boolValue];
    _auto.onTintColor = UIColor.systemGreenColor;
    [_auto addTarget:self action:@selector(autoChanged) forControlEvents:UIControlEventValueChanged];
    _autoRow = [[UIStackView alloc] initWithArrangedSubviews:@[l, _auto]];
    _autoRow.alignment = UIStackViewAlignmentCenter;
}

- (void)kindChanged {
    NSInteger k = _kind.selectedSegmentIndex;
    _s[@"kind"] = @(k);
    NSString *unit = _s[@"unit"];
    if (k == PTKindFixed && ![unit length]) _s[@"unit"] = @"phòng";
    [self reload];
}

- (void)autoChanged { _s[@"auto"] = @(_auto.on); }

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    NSInteger k = [_s[@"kind"] integerValue];
    double price = [_s[@"price"] doubleValue];
    NSString *unit = [_s[@"unit"] length] ? _s[@"unit"] : @"đơn vị";

    NSMutableArray *secs = [NSMutableArray array];
    [secs addObject:[PTSection title:@"Thông tin" rows:@[
        [PTRow field:@"Tên dịch vụ" value:[_s[@"name"] length] ? _s[@"name"] : @"Chạm để đặt tên"
                 tap:^(UIView *src) { [ws editKey:@"name" title:@"Tên dịch vụ" hint:@"VD: Máy giặt chung" number:NO]; }],
        [PTRow field:@"Đơn giá" value:PTMoney(price)
                 tap:^(UIView *src) { [ws editKey:@"price" title:@"Đơn giá (đ)" hint:@"VD: 50000" number:YES]; }],
        [PTRow field:@"Đơn vị" value:unit
                 tap:^(UIView *src) { [ws editKey:@"unit" title:@"Đơn vị" hint:@"VD: kWh, m³, người, xe, phòng" number:NO]; }],
    ]]];

    NSArray *explain = @[
        @"Lấy chỉ số mới trừ chỉ số cũ rồi nhân đơn giá. Dùng cho điện, nước có công tơ.",
        @"Mỗi phòng trả một khoản cố định mỗi tháng. Dùng cho thang máy, vệ sinh chung, rác, wifi…",
        @"Nhân đơn giá với số lượng của từng phòng: số người, số xe… Sửa số lượng riêng trong từng phòng.",
    ];
    [secs addObject:[[PTSection title:@"Cách tính tiền" rows:@[[PTRow control:_kind height:48 boxed:NO]]] foot:explain[k]]];

    NSMutableArray *apply = [NSMutableArray arrayWithObject:[PTRow control:_autoRow height:56 boxed:YES]];
    if (k == PTKindQty)
        [apply addObject:[PTRow field:@"Số lượng mặc định" value:PTQty([_s[@"defQty"] doubleValue])
                                  tap:^(UIView *src) { [ws editKey:@"defQty" title:@"Số lượng mặc định" hint:@"VD: 1" number:YES]; }]];
    NSString *applyFoot = _orig ? nil : @"Khi lưu, nếu bật tự thêm, dịch vụ sẽ được bật cho tất cả phòng hiện có của nhà.";
    [secs addObject:[[PTSection title:@"Áp dụng" rows:apply] foot:applyFoot]];

    // Preview
    double q = k == PTKindMeter ? 100 : k == PTKindFixed ? 1 : [_s[@"defQty"] doubleValue];
    NSString *qty = k == PTKindFixed ? @"1" : [NSString stringWithFormat:@"%@ %@", PTQty(q), unit];
    [secs addObject:[[PTSection title:@"Xem trước trên hoá đơn" rows:@[
        [PTRow header:@[[PTCol t:@"Khoản"], [[[PTCol t:@"SL"] w:80] right], [[[PTCol t:@"Đơn giá"] w:86] right], [[[PTCol t:@"Thành tiền"] w:100] right]]],
        [PTRow cols:@[[[PTCol t:[_s[@"name"] length] ? _s[@"name"] : @"Dịch vụ"] b],
                      [[[[PTCol t:qty] w:80] right] c:UIColor.secondaryLabelColor],
                      [[[PTCol t:PTNumber(price)] w:86] right],
                      [[[[PTCol t:PTNumber(price * q)] w:100] right] b]]],
    ]] foot:k == PTKindMeter ? @"Ví dụ khi phòng dùng 100 đơn vị trong tháng." : nil]];

    if (_orig) {
        NSMutableDictionary *house = _h, *orig = _orig;
        [secs addObject:[PTSection title:nil rows:@[
            [PTRow button:@"Bật cho tất cả phòng hiện có" color:PTTint() tap:^(UIView *src) {
                NSInteger n = [PTStore.shared applyService:orig toAllRoomsOf:house];
                PTAlert(ws, @"Xong", [NSString stringWithFormat:@"Đã bật thêm cho %ld phòng.", (long)n]);
            }],
            [PTRow button:@"Xoá dịch vụ" color:UIColor.systemRedColor tap:^(UIView *src) {
                PTSheet(ws, @"Xoá dịch vụ này khỏi nhà?", src, @[@[@"Xoá", @(UIAlertActionStyleDestructive), ^{
                    [PTStore.shared removeService:orig fromHouse:house];
                    [ws.navigationController popViewControllerAnimated:YES];
                }]]);
            }],
        ]]];
    }
    return secs;
}

- (void)editKey:(NSString *)key title:(NSString *)title hint:(NSString *)hint number:(BOOL)number {
    NSString *cur = number ? PTQty([_s[key] doubleValue]) : _s[key];
    if (number) cur = [cur stringByReplacingOccurrencesOfString:@"." withString:@""];
    PTPrompt(self, title, nil, @[@[hint, cur ?: @"", @(number ? 1 : 0)]], ^(NSArray<NSString *> *v) {
        self->_s[key] = number ? @(PTNum(v[0])) : v[0];
        [self reload];
    });
}

- (void)save {
    if (![_s[@"name"] length]) { PTAlert(self, @"Thiếu tên dịch vụ", @"Hãy đặt tên cho dịch vụ."); return; }
    if ([_s[@"defQty"] doubleValue] <= 0) _s[@"defQty"] = @1;
    PTStore *st = PTStore.shared;
    if (_orig) {
        [_orig setDictionary:_s];
        [st save];
    } else {
        [_h[@"services"] addObject:_s];
        if ([_s[@"auto"] boolValue]) [st applyService:_s toAllRoomsOf:_h];
        [st save];
    }
    [self.navigationController popViewControllerAnimated:YES];
}

@end
