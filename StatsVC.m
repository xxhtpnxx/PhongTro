#import "PTControllers.h"

static void PTText(NSString *s, CGRect r, UIFont *f, UIColor *c, NSTextAlignment a) {
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
    ps.alignment = a;
    ps.lineBreakMode = NSLineBreakByTruncatingTail;
    [s drawInRect:r withAttributes:@{NSFontAttributeName: f, NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: ps}];
}

static NSString *PTMillions(double v) {
    if (v <= 0) return @"";
    double m = v / 1e6;
    NSString *s = m >= 10 ? [NSString stringWithFormat:@"%.0f", m] : [NSString stringWithFormat:@"%.1f", m];
    return [s stringByReplacingOccurrencesOfString:@"." withString:@","];
}

// Grouped columns: paid (tint) and unpaid (red) per month
@interface PTBarChart : UIView
@property (nonatomic, copy) NSArray<NSString *> *labels;
@property (nonatomic, copy) NSArray<NSNumber *> *paid, *unpaid;
@end

@implementation PTBarChart

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)traitCollectionDidChange:(UITraitCollection *)p { [super traitCollectionDidChange:p]; [self setNeedsDisplay]; }

- (void)drawRect:(CGRect)rect {
    CGFloat W = self.bounds.size.width, H = self.bounds.size.height;
    CGFloat top = 26, labelH = 20, legendH = 26;
    CGFloat y0 = H - labelH - legendH, chartH = y0 - top;
    double max = 1;
    for (NSUInteger i = 0; i < self.labels.count; i++)
        max = MAX(max, MAX(self.paid[i].doubleValue, self.unpaid[i].doubleValue));

    NSUInteger n = self.labels.count;
    CGFloat slot = n ? W / n : W, bw = MIN(20, slot * 0.3);
    UIFont *small = [UIFont systemFontOfSize:10.5 weight:UIFontWeightSemibold];
    for (NSUInteger i = 0; i < n; i++) {
        CGFloat cx = slot * i + slot / 2;
        double p = self.paid[i].doubleValue, u = self.unpaid[i].doubleValue;
        CGFloat ph = chartH * p / max, uh = chartH * u / max;
        [PTTint() setFill];
        if (ph > 0) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx - bw - 1.5, y0 - ph, bw, ph)
                                           byRoundingCorners:UIRectCornerTopLeft | UIRectCornerTopRight cornerRadii:CGSizeMake(4, 4)] fill];
        [UIColor.systemRedColor setFill];
        if (uh > 0) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(cx + 1.5, y0 - uh, bw, uh)
                                           byRoundingCorners:UIRectCornerTopLeft | UIRectCornerTopRight cornerRadii:CGSizeMake(4, 4)] fill];
        if (p > 0) PTText(PTMillions(p), CGRectMake(cx - bw - 14, y0 - ph - 15, bw + 24, 14), small, UIColor.secondaryLabelColor, NSTextAlignmentCenter);
        PTText(self.labels[i], CGRectMake(cx - slot / 2, y0 + 4, slot, 16), [UIFont systemFontOfSize:12], UIColor.secondaryLabelColor, NSTextAlignmentCenter);
    }
    [UIColor.separatorColor setFill];
    UIRectFill(CGRectMake(0, y0, W, 1.0 / UIScreen.mainScreen.scale));

    CGFloat ly = H - legendH + 6;
    [PTTint() setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(0, ly + 3, 10, 10) cornerRadius:2] fill];
    PTText(@"Đã thu", CGRectMake(14, ly, 80, 16), [UIFont systemFontOfSize:12.5], UIColor.secondaryLabelColor, NSTextAlignmentLeft);
    [UIColor.systemRedColor setFill];
    [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(84, ly + 3, 10, 10) cornerRadius:2] fill];
    PTText(@"Còn nợ", CGRectMake(98, ly, 80, 16), [UIFont systemFontOfSize:12.5], UIColor.secondaryLabelColor, NSTextAlignmentLeft);
    PTText(@"triệu đồng, theo tháng của hoá đơn", CGRectMake(W - 200, ly, 200, 16), [UIFont systemFontOfSize:11], UIColor.tertiaryLabelColor, NSTextAlignmentRight);
}

@end

// Horizontal bars, one per house
@interface PTHBars : UIView
@property (nonatomic, copy) NSArray<NSString *> *names;
@property (nonatomic, copy) NSArray<NSNumber *> *values;
@end

@implementation PTHBars

- (instancetype)initWithFrame:(CGRect)frame {
    if ((self = [super initWithFrame:frame])) {
        self.backgroundColor = UIColor.clearColor;
        self.contentMode = UIViewContentModeRedraw;
    }
    return self;
}

- (void)traitCollectionDidChange:(UITraitCollection *)p { [super traitCollectionDidChange:p]; [self setNeedsDisplay]; }

- (void)drawRect:(CGRect)rect {
    CGFloat W = self.bounds.size.width;
    double max = 1;
    for (NSNumber *v in self.values) max = MAX(max, v.doubleValue);
    CGFloat nameW = 104, valW = 64, y = 12, rowH = 30;
    CGFloat trackW = W - nameW - valW - 12;
    for (NSUInteger i = 0; i < self.names.count; i++) {
        double v = self.values[i].doubleValue;
        PTText(self.names[i], CGRectMake(0, y + 5, nameW - 6, 18), [UIFont systemFontOfSize:14], UIColor.labelColor, NSTextAlignmentLeft);
        [UIColor.tertiarySystemFillColor setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(nameW, y + 8, trackW, 12) cornerRadius:6] fill];
        [PTTint() setFill];
        CGFloat w = MAX(v > 0 ? 12 : 0, trackW * v / max);
        if (w > 0) [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(nameW, y + 8, w, 12) cornerRadius:6] fill];
        NSString *t = v > 0 ? [PTMillions(v) stringByAppendingString:@"tr"] : @"0";
        PTText(t, CGRectMake(W - valW, y + 5, valW, 18), [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightBold],
               UIColor.labelColor, NSTextAlignmentRight);
        y += rowH;
    }
}

@end

// Tab 1: dashboard
@implementation StatsVC {
    PTBarChart *_chart;
    PTHBars *_bars;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Tổng quan";
    _chart = [PTBarChart new];
    _bars = [PTHBars new];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    PTStore *s = PTStore.shared;
    NSString *now = PTMonth(), *prev = PTMonthOffset(-1);

    NSInteger rooms = 0, rented = 0, needBill = 0, billed = 0;
    for (NSDictionary *h in s.houses)
        for (NSDictionary *r in h[@"rooms"]) {
            rooms++;
            if (![s isRented:r]) continue;
            rented++;
            needBill++;
            if ([s hasBillThisMonth:r]) billed++;
        }
    NSArray *unpaid = s.unpaidBills;
    double debt = 0;
    for (NSDictionary *it in unpaid) debt += [it[@"bill"][@"total"] doubleValue];
    double got = [s collectedInMonth:now], gotPrev = [s collectedInMonth:prev];

    NSString *change;
    UIColor *changeColor = UIColor.secondaryLabelColor;
    NSString *prevShort = [@"T" stringByAppendingString:@([[prev componentsSeparatedByString:@"/"].firstObject integerValue]).stringValue];
    if (gotPrev > 0) {
        double pct = (got - gotPrev) / gotPrev * 100;
        change = [NSString stringWithFormat:@"%@ %.0f%% so với %@", pct >= 0 ? @"▲" : @"▼", fabs(pct), prevShort];
        changeColor = pct >= 0 ? UIColor.systemGreenColor : UIColor.systemRedColor;
    } else {
        change = [NSString stringWithFormat:@"%@: chưa có", prevShort];
    }

    PTCol *c1 = [[[PTCol t:PTNumber(got)] cap:[NSString stringWithFormat:@"Đã thu tháng %@", now]] s:change];
    PTCol *c2 = [[[[PTCol t:PTNumber(debt)] cap:@"Còn nợ"] s:[NSString stringWithFormat:@"%lu khoản", (unsigned long)unpaid.count]]
                 c:debt > 0 ? UIColor.systemRedColor : UIColor.systemGreenColor];
    NSInteger pctFull = rooms ? (NSInteger)round(100.0 * rented / rooms) : 0;
    PTCol *c3 = [[[PTCol t:[NSString stringWithFormat:@"%ld%%", (long)pctFull]] cap:@"Tỉ lệ lấp đầy"]
                 s:[NSString stringWithFormat:@"%ld/%ld phòng", (long)rented, (long)rooms]];
    PTCol *c4 = [[[PTCol t:[NSString stringWithFormat:@"%ld/%ld", (long)billed, (long)needBill]] cap:@"Đã tính tiền tháng này"]
                 s:billed < needBill ? [NSString stringWithFormat:@"còn %ld phòng chưa tính", (long)(needBill - billed)] : @"đủ cả"];
    if (billed < needBill) c4.color = UIColor.systemOrangeColor;

    // 6-month chart
    NSMutableArray *labels = [NSMutableArray array], *paid = [NSMutableArray array], *owe = [NSMutableArray array];
    for (NSInteger k = -5; k <= 0; k++) {
        NSString *m = PTMonthOffset(k);
        double p = 0, u = 0;
        [s billTotalsForMonth:m paid:&p unpaid:&u];
        [labels addObject:[@"T" stringByAppendingString:@([[m componentsSeparatedByString:@"/"].firstObject integerValue]).stringValue]];
        [paid addObject:@(p)];
        [owe addObject:@(u)];
    }
    _chart.labels = labels;
    _chart.paid = paid;
    _chart.unpaid = owe;
    [_chart setNeedsDisplay];

    NSMutableArray *names = [NSMutableArray array], *vals = [NSMutableArray array];
    for (NSDictionary *h in s.houses) {
        NSString *n = h[@"name"];
        if ([n hasPrefix:@"Nhà "] && n.length > 4) n = [n substringFromIndex:4];
        [names addObject:n];
        [vals addObject:@([s rentOfHouse:h])];
    }
    _bars.names = names;
    _bars.values = vals;
    [_bars setNeedsDisplay];

    NSMutableArray *secs = [NSMutableArray array];
    [secs addObject:[PTSection title:[NSString stringWithFormat:@"%lu nhà · %ld phòng", (unsigned long)s.houses.count, (long)rooms] rows:@[
        [[PTRow cols:@[c1, c2]] h:84],
        [[PTRow cols:@[c3, c4]] h:84],
    ]]];
    [secs addObject:[PTSection title:@"Thu và nợ 6 tháng" rows:@[[PTRow control:_chart height:230 boxed:YES]]]];
    if (s.houses.count)
        [secs addObject:[PTSection title:@"Tiền phòng mỗi tháng theo nhà"
                                    rows:@[[PTRow control:_bars height:24 + 30 * s.houses.count boxed:YES]]]];
    [secs addObject:[PTSection title:@"Việc cần làm" rows:@[
        [PTRow button:[NSString stringWithFormat:@"⚡ Ghi điện nước tháng %@", now] color:PTTint() tap:^(UIView *src) { [ws pickHouse:src]; }],
        [PTRow button:[NSString stringWithFormat:@"Xem %lu khoản còn nợ", (unsigned long)unpaid.count] color:UIColor.systemRedColor
                  tap:^(UIView *src) { ws.tabBarController.selectedIndex = 2; }],
    ]]];
    return secs;
}

- (void)pickHouse:(UIView *)src {
    NSArray *houses = PTStore.shared.houses;
    if (!houses.count) { PTAlert(self, @"Chưa có nhà", @"Thêm nhà ở tab Nhà trọ trước."); return; }
    if (houses.count == 1) {
        [self.navigationController pushViewController:[[MeterVC alloc] initWithHouse:houses[0]] animated:YES];
        return;
    }
    NSMutableArray *items = [NSMutableArray array];
    for (NSMutableDictionary *h in houses)
        [items addObject:@[h[@"name"], @(UIAlertActionStyleDefault), ^{
            [self.navigationController pushViewController:[[MeterVC alloc] initWithHouse:h] animated:YES];
        }]];
    PTSheet(self, @"Ghi điện nước cho nhà nào?", src, items);
}

@end
