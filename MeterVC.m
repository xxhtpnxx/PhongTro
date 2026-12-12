#import "PTControllers.h"

// One row of the bulk meter screen: room badge + one input per meter service
@interface PTMeterRow : UIView
@property (nonatomic, strong) UILabel *badge, *note;
@property (nonatomic, strong) NSMutableArray<UILabel *> *caps, *uses;
@property (nonatomic, strong) NSMutableArray<UITextField *> *fields;
@end

@implementation PTMeterRow

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        _badge = [UILabel new];
        _badge.font = [UIFont systemFontOfSize:14 weight:UIFontWeightBold];
        _badge.textAlignment = NSTextAlignmentCenter;
        _badge.textColor = PTTint();
        _badge.backgroundColor = [PTTint() colorWithAlphaComponent:0.16];
        _badge.layer.cornerRadius = 7;
        _badge.layer.masksToBounds = YES;
        _badge.adjustsFontSizeToFitWidth = YES;
        _badge.minimumScaleFactor = 0.7;
        [self addSubview:_badge];
        _note = [UILabel new];
        _note.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
        _note.numberOfLines = 2;
        [self addSubview:_note];
        _caps = [NSMutableArray array];
        _uses = [NSMutableArray array];
        _fields = [NSMutableArray array];
    }
    return self;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat bw = 62;
    NSUInteger n = _fields.count;
    if (n == 0) {
        _badge.frame = CGRectMake(0, (H - 28) / 2, bw, 28);
        _note.frame = CGRectMake(bw + 12, 0, W - bw - 12, H);
        return;
    }
    _badge.frame = CGRectMake(0, 26, bw, 28);
    _note.frame = CGRectMake(0, 58, bw, 16);
    CGFloat x0 = bw + 10, gap = 8;
    CGFloat cw = (W - x0 - gap * (n - 1)) / n;
    for (NSUInteger i = 0; i < n; i++) {
        CGFloat x = x0 + i * (cw + gap);
        _caps[i].frame = CGRectMake(x, 6, cw, 16);
        _fields[i].frame = CGRectMake(x, 24, cw, 36);
        _uses[i].frame = CGRectMake(x, 62, cw, 16);
    }
}

@end

// Tab-less screen: enter this month's readings for every rented room of a house
@implementation MeterVC {
    NSMutableDictionary *_h;
    NSMutableArray<NSMutableDictionary *> *_rooms;        // rooms that still need a bill
    NSMutableArray<NSMutableDictionary *> *_done;         // rooms already billed this month
    NSMutableArray<NSArray<NSDictionary *> *> *_svc;      // meter services per room
    NSMutableArray<PTMeterRow *> *_rows;
    NSMutableArray<UITextField *> *_order;
    UILabel *_info;
    UIToolbar *_bar;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house {
    if ((self = [super init])) _h = house;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Ghi điện nước";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithTitle:@"Tạo HĐ" style:UIBarButtonItemStyleDone
                                                                             target:self action:@selector(create)];
    self.tableView.keyboardDismissMode = UIScrollViewKeyboardDismissModeInteractive;

    _bar = [[UIToolbar alloc] initWithFrame:CGRectMake(0, 0, 320, 44)];
    _bar.items = @[
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.up"] style:UIBarButtonItemStylePlain target:self action:@selector(prevField)],
        [[UIBarButtonItem alloc] initWithImage:[UIImage systemImageNamed:@"chevron.down"] style:UIBarButtonItemStylePlain target:self action:@selector(nextField)],
        [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemFlexibleSpace target:nil action:nil],
        [[UIBarButtonItem alloc] initWithTitle:@"Tiếp" style:UIBarButtonItemStylePlain target:self action:@selector(nextField)],
        [[UIBarButtonItem alloc] initWithTitle:@"Xong" style:UIBarButtonItemStyleDone target:self action:@selector(doneEditing)],
    ];

    _info = [UILabel new];
    _info.numberOfLines = 2;
    _info.font = [UIFont systemFontOfSize:15];

    [self buildRows];
    [self recompute];
}

- (void)buildRows {
    PTStore *s = PTStore.shared;
    NSDictionary *draft = [_h[@"draft"] isKindOfClass:NSDictionary.class] ? _h[@"draft"] : @{};
    _rooms = [NSMutableArray array];
    _done = [NSMutableArray array];
    _svc = [NSMutableArray array];
    _rows = [NSMutableArray array];
    _order = [NSMutableArray array];

    for (NSMutableDictionary *r in _h[@"rooms"]) {
        if (![s isRented:r]) continue;
        if ([s hasBillThisMonth:r]) { [_done addObject:r]; continue; }
        NSMutableArray *meters = [NSMutableArray array];
        for (NSDictionary *sv in _h[@"services"])
            if ([sv[@"kind"] integerValue] == PTKindMeter && [s useOf:sv room:r] > 0) [meters addObject:sv];

        PTMeterRow *row = [PTMeterRow new];
        row.badge.text = r[@"name"];
        if (!meters.count) {
            row.note.text = @"Không có công tơ, chỉ tính tiền phòng và dịch vụ cố định.";
            row.note.textColor = UIColor.secondaryLabelColor;
        }
        NSDictionary *saved = [draft[r[@"id"]] isKindOfClass:NSDictionary.class] ? draft[r[@"id"]] : @{};
        for (NSDictionary *sv in meters) {
            UILabel *cap = [UILabel new];
            cap.font = [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold];
            cap.textColor = UIColor.secondaryLabelColor;
            cap.adjustsFontSizeToFitWidth = YES;
            cap.minimumScaleFactor = 0.75;
            cap.text = [NSString stringWithFormat:@"%@ · cũ %@", sv[@"name"], PTQty([s meterOf:sv room:r])];
            UITextField *f = [UITextField new];
            f.borderStyle = UITextBorderStyleRoundedRect;
            f.keyboardType = UIKeyboardTypeNumberPad;
            f.textAlignment = NSTextAlignmentRight;
            f.font = [UIFont monospacedDigitSystemFontOfSize:17 weight:UIFontWeightRegular];
            f.placeholder = @"Nhập…";
            f.inputAccessoryView = _bar;
            f.text = [saved[sv[@"id"]] isKindOfClass:NSString.class] ? saved[sv[@"id"]] : @"";
            [f addTarget:self action:@selector(recompute) forControlEvents:UIControlEventEditingChanged];
            UILabel *use = [UILabel new];
            use.font = [UIFont systemFontOfSize:12];
            use.textAlignment = NSTextAlignmentRight;
            use.adjustsFontSizeToFitWidth = YES;
            [row addSubview:cap];
            [row addSubview:f];
            [row addSubview:use];
            [row.caps addObject:cap];
            [row.fields addObject:f];
            [row.uses addObject:use];
            [_order addObject:f];
        }
        [_rooms addObject:r];
        [_svc addObject:meters];
        [_rows addObject:row];
    }
}

// Readings typed for a room, or nil if any box is still empty / invalid
- (NSDictionary *)readingsAt:(NSUInteger)i valid:(BOOL *)valid {
    PTStore *s = PTStore.shared;
    NSMutableDictionary *rd = [NSMutableDictionary dictionary];
    BOOL ok = YES, complete = YES;
    NSArray *meters = _svc[i];
    for (NSUInteger k = 0; k < meters.count; k++) {
        NSString *t = _rows[i].fields[k].text;
        if (!t.length) { complete = NO; continue; }
        double now = PTNum(t), old = [s meterOf:meters[k] room:_rooms[i]];
        if (now < old) ok = NO;
        rd[meters[k][@"id"]] = @(now);
    }
    if (valid) *valid = ok;
    return complete ? rd : nil;
}

- (void)recompute {
    PTStore *s = PTStore.shared;
    NSInteger filled = 0;
    double sum = 0;
    for (NSUInteger i = 0; i < _rooms.count; i++) {
        NSArray *meters = _svc[i];
        for (NSUInteger k = 0; k < meters.count; k++) {
            NSString *t = _rows[i].fields[k].text;
            UILabel *use = _rows[i].uses[k];
            double old = [s meterOf:meters[k] room:_rooms[i]];
            if (!t.length) { use.text = @""; continue; }
            double now = PTNum(t);
            if (now < old) { use.text = @"Nhỏ hơn số cũ!"; use.textColor = UIColor.systemRedColor; }
            else { use.text = [NSString stringWithFormat:@"dùng %@ %@", PTQty(now - old), meters[k][@"unit"]]; use.textColor = UIColor.secondaryLabelColor; }
        }
        BOOL ok = YES;
        NSDictionary *rd = [self readingsAt:i valid:&ok];
        if (rd && ok) {
            filled++;
            sum += [s previewTotalForRoom:_rooms[i] house:_h readings:rd];
            _rows[i].note.text = meters.count ? @"✓ Đủ" : _rows[i].note.text;
            if (meters.count) _rows[i].note.textColor = UIColor.systemGreenColor;
        } else if (meters.count) {
            _rows[i].note.text = @"";
        }
    }
    NSString *line1 = [NSString stringWithFormat:@"Đã ghi %ld/%lu phòng", (long)filled, (unsigned long)_rooms.count];
    NSString *line2 = [NSString stringWithFormat:@"Tạm tính: %@", PTMoney(sum)];
    NSMutableAttributedString *a = [[NSMutableAttributedString alloc] initWithString:[NSString stringWithFormat:@"%@\n%@", line1, line2]
        attributes:@{NSFontAttributeName: [UIFont systemFontOfSize:14], NSForegroundColorAttributeName: UIColor.secondaryLabelColor}];
    [a addAttributes:@{NSFontAttributeName: [UIFont systemFontOfSize:16 weight:UIFontWeightBold], NSForegroundColorAttributeName: UIColor.labelColor}
               range:NSMakeRange(line1.length + 1, line2.length)];
    _info.attributedText = a;
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    NSMutableArray *secs = [NSMutableArray array];
    [secs addObject:[PTSection title:[NSString stringWithFormat:@"%@ · tháng %@", _h[@"name"], PTMonth()]
                                rows:@[[PTRow control:_info height:62 boxed:YES]]]];

    NSMutableArray *rows = [NSMutableArray array];
    for (PTMeterRow *r in _rows) [rows addObject:[PTRow control:r height:r.fields.count ? 92 : 64 boxed:YES]];
    if (!rows.count) [rows addObject:[PTRow note:@"Tất cả phòng đang thuê đã có hoá đơn tháng này."]];
    [secs addObject:[[PTSection title:[NSString stringWithFormat:@"Phòng cần ghi (%lu)", (unsigned long)_rooms.count] rows:rows]
                     foot:@"Bấm Tiếp trên bàn phím để sang ô sau. Phòng chưa nhập đủ sẽ được bỏ qua khi tạo hoá đơn."]];

    if (_done.count) {
        NSMutableArray *names = [NSMutableArray array];
        for (NSDictionary *r in _done) [names addObject:r[@"name"]];
        [secs addObject:[PTSection title:@"Đã có hoá đơn tháng này" rows:@[[PTRow note:[names componentsJoinedByString:@", "]]]]];
    }

    if (_rooms.count) {
        [secs addObject:[PTSection title:nil rows:@[
            [PTRow button:@"Tạo hoá đơn cho các phòng đã ghi" color:PTTint() tap:^(UIView *src) { [ws create]; }],
            [PTRow button:@"Lưu nháp" color:PTTint() tap:^(UIView *src) { [ws saveDraft:YES]; }],
        ]]];
    }
    return secs;
}

#pragma mark - Keyboard

- (void)moveBy:(NSInteger)d {
    NSUInteger i = [_order indexOfObjectPassingTest:^BOOL(UITextField *f, NSUInteger idx, BOOL *stop) { return f.isFirstResponder; }];
    if (i == NSNotFound) return;
    NSInteger j = (NSInteger)i + d;
    if (j < 0 || j >= (NSInteger)_order.count) { [self doneEditing]; return; }
    UITextField *f = _order[j];
    [f becomeFirstResponder];
    CGRect r = [self.tableView convertRect:f.bounds fromView:f];
    [self.tableView scrollRectToVisible:CGRectInset(r, 0, -60) animated:YES];
}
- (void)nextField  { [self moveBy:1]; }
- (void)prevField  { [self moveBy:-1]; }
- (void)doneEditing { [self.view endEditing:YES]; }

#pragma mark - Save / create

- (void)saveDraft:(BOOL)announce {
    NSMutableDictionary *draft = [NSMutableDictionary dictionary];
    for (NSUInteger i = 0; i < _rooms.count; i++) {
        NSMutableDictionary *vals = [NSMutableDictionary dictionary];
        NSArray *meters = _svc[i];
        for (NSUInteger k = 0; k < meters.count; k++)
            if (_rows[i].fields[k].text.length) vals[meters[k][@"id"]] = _rows[i].fields[k].text;
        if (vals.count) draft[_rooms[i][@"id"]] = vals;
    }
    _h[@"draft"] = draft;
    [PTStore.shared save];
    if (announce) PTAlert(self, @"Đã lưu nháp", @"Lần sau mở lại màn này, số đã nhập vẫn còn.");
}

- (void)create {
    [self doneEditing];
    PTStore *s = PTStore.shared;
    NSMutableArray *ready = [NSMutableArray array];   // @[room, readings]
    NSMutableArray *bad = [NSMutableArray array];
    for (NSUInteger i = 0; i < _rooms.count; i++) {
        BOOL ok = YES;
        NSDictionary *rd = [self readingsAt:i valid:&ok];
        if (!rd) continue;
        if (!ok) { [bad addObject:_rooms[i][@"name"]]; continue; }
        [ready addObject:@[_rooms[i], rd]];
    }
    if (bad.count) {
        PTAlert(self, @"Chỉ số không hợp lệ",
                [NSString stringWithFormat:@"Phòng %@ có số mới nhỏ hơn số cũ. Hãy sửa lại.", [bad componentsJoinedByString:@", "]]);
        return;
    }
    if (!ready.count) { PTAlert(self, @"Chưa có phòng nào ghi đủ", @"Nhập số điện, nước mới cho ít nhất một phòng."); return; }

    double sum = 0;
    for (NSArray *x in ready) sum += [s previewTotalForRoom:x[0] house:_h readings:x[1]];
    NSString *msg = [NSString stringWithFormat:@"Tạo %lu hoá đơn tháng %@, tổng %@?", (unsigned long)ready.count, PTMonth(), PTMoney(sum)];
    PTSheet(self, msg, self.view, @[@[@"Tạo hoá đơn", @(UIAlertActionStyleDefault), ^{
        [self saveDraft:NO];
        NSMutableDictionary *draft = [self->_h[@"draft"] mutableCopy];
        for (NSArray *x in ready) {
            [s makeBillForRoom:x[0] house:self->_h readings:x[1] other:0];
            [draft removeObjectForKey:((NSDictionary *)x[0])[@"id"]];
        }
        self->_h[@"draft"] = draft;
        [s save];
        UIAlertController *a = [UIAlertController alertControllerWithTitle:@"Xong"
            message:[NSString stringWithFormat:@"Đã tạo %lu hoá đơn. Xem trong từng phòng hoặc tab Công nợ.", (unsigned long)ready.count]
            preferredStyle:UIAlertControllerStyleAlert];
        [a addAction:[UIAlertAction actionWithTitle:@"OK" style:UIAlertActionStyleDefault handler:^(UIAlertAction *x) {
            [self.navigationController popViewControllerAnimated:YES];
        }]];
        [self presentViewController:a animated:YES completion:nil];
    }]]);
}

@end
