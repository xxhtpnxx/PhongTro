#import "PTStore.h"
#import "PTUtil.h"

static NSString *PTID(void) { return NSUUID.UUID.UUIDString; }

@implementation PTStore

+ (instancetype)shared {
    static PTStore *s;
    static dispatch_once_t once;
    dispatch_once(&once, ^{ s = [PTStore new]; [s load]; });
    return s;
}

#pragma mark - Persistence

- (NSString *)path {
    NSString *dir = [NSSearchPathForDirectoriesInDomains(NSApplicationSupportDirectory, NSUserDomainMask, YES).firstObject
                     stringByAppendingPathComponent:@"PhongTro"];
    [[NSFileManager defaultManager] createDirectoryAtPath:dir withIntermediateDirectories:YES attributes:nil error:nil];
    return [dir stringByAppendingPathComponent:@"data-v2.json"];
}

- (BOOL)applyRoot:(id)root {
    if (![root isKindOfClass:NSDictionary.class] || ![root[@"houses"] isKindOfClass:NSArray.class]) return NO;
    self.houses = root[@"houses"];
    return YES;
}

- (void)load {
    NSData *d = [NSData dataWithContentsOfFile:self.path];
    id root = d ? [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil] : nil;
    if (![self applyRoot:root]) [self resetSample];
}

- (void)save {
    [[self exportJSON] writeToFile:self.path atomically:YES encoding:NSUTF8StringEncoding error:nil];
}

- (NSString *)exportJSON {
    NSData *d = [NSJSONSerialization dataWithJSONObject:@{@"version": @2, @"houses": self.houses}
                                                options:NSJSONWritingPrettyPrinted error:nil];
    return [[NSString alloc] initWithData:d encoding:NSUTF8StringEncoding];
}

- (BOOL)importJSON:(NSString *)json {
    NSData *d = [json dataUsingEncoding:NSUTF8StringEncoding];
    if (!d) return NO;
    id root = [NSJSONSerialization JSONObjectWithData:d options:NSJSONReadingMutableContainers error:nil];
    if (![self applyRoot:root]) return NO;
    [self save];
    return YES;
}

#pragma mark - Houses, rooms, services

- (NSMutableDictionary *)newService:(NSString *)name kind:(NSInteger)kind price:(double)price
                               unit:(NSString *)unit autoAdd:(BOOL)autoAdd defQty:(double)defQty {
    return [@{@"id": PTID(), @"name": name ?: @"", @"kind": @(kind), @"price": @(price),
              @"unit": unit ?: @"", @"auto": @(autoAdd), @"defQty": @(defQty > 0 ? defQty : 1)} mutableCopy];
}

- (NSMutableArray *)defaultServices {
    return [@[[self newService:@"Điện" kind:PTKindMeter price:3500 unit:@"kWh" autoAdd:YES defQty:1],
              [self newService:@"Nước" kind:PTKindMeter price:20000 unit:@"m³" autoAdd:YES defQty:1],
              [self newService:@"Rác" kind:PTKindFixed price:20000 unit:@"phòng" autoAdd:YES defQty:1],
              [self newService:@"Wifi" kind:PTKindFixed price:100000 unit:@"phòng" autoAdd:YES defQty:1],
              [self newService:@"Gửi xe máy" kind:PTKindQty price:100000 unit:@"xe" autoAdd:YES defQty:1]] mutableCopy];
}

- (NSMutableDictionary *)newHouse:(NSString *)name address:(NSString *)address {
    NSMutableDictionary *h = [@{@"id": PTID(), @"name": name, @"address": address ?: @"",
                                @"services": [self defaultServices], @"rooms": [NSMutableArray array]} mutableCopy];
    [self.houses addObject:h];
    [self save];
    return h;
}

- (NSMutableDictionary *)addRoomTo:(NSMutableDictionary *)house name:(NSString *)name price:(double)price {
    NSMutableDictionary *r = [@{@"id": PTID(), @"name": name, @"price": @(price), @"deposit": @(price),
                                @"tenantName": @"", @"tenantPhone": @"", @"tenantStart": @"",
                                @"use": [NSMutableDictionary dictionary], @"meter": [NSMutableDictionary dictionary],
                                @"bills": [NSMutableArray array]} mutableCopy];
    for (NSDictionary *s in house[@"services"])
        if ([s[@"auto"] boolValue]) [self setUse:s room:r on:YES];
    [house[@"rooms"] addObject:r];
    return r;
}

- (void)setUse:(NSDictionary *)s room:(NSMutableDictionary *)r on:(BOOL)on {
    NSString *sid = s[@"id"];
    if (![r[@"use"] isKindOfClass:NSMutableDictionary.class]) r[@"use"] = [NSMutableDictionary dictionary];
    if (![r[@"meter"] isKindOfClass:NSMutableDictionary.class]) r[@"meter"] = [NSMutableDictionary dictionary];
    NSMutableDictionary *use = r[@"use"], *meter = r[@"meter"];
    if (!on) { [use removeObjectForKey:sid]; return; }
    NSInteger kind = [s[@"kind"] integerValue];
    use[sid] = kind == PTKindQty ? (s[@"defQty"] ?: @1) : @1;
    if (kind == PTKindMeter && !meter[sid]) meter[sid] = @0;
}

- (NSInteger)applyService:(NSDictionary *)s toAllRoomsOf:(NSMutableDictionary *)house {
    NSInteger n = 0;
    for (NSMutableDictionary *r in house[@"rooms"])
        if ([self useOf:s room:r] <= 0) { [self setUse:s room:r on:YES]; n++; }
    [self save];
    return n;
}

- (void)removeService:(NSDictionary *)s fromHouse:(NSMutableDictionary *)house {
    NSString *sid = s[@"id"];
    for (NSMutableDictionary *r in house[@"rooms"]) {
        [r[@"use"] removeObjectForKey:sid];
        [r[@"meter"] removeObjectForKey:sid];
    }
    [house[@"services"] removeObjectIdenticalTo:s];
    [self save];
}

- (double)useOf:(NSDictionary *)s room:(NSDictionary *)r   { return [r[@"use"][s[@"id"]] doubleValue]; }
- (double)meterOf:(NSDictionary *)s room:(NSDictionary *)r { return [r[@"meter"][s[@"id"]] doubleValue]; }

#pragma mark - Bills

- (NSArray *)linesForRoom:(NSDictionary *)r house:(NSDictionary *)h readings:(NSDictionary *)readings
                    other:(double)other total:(double *)outTotal {
    NSMutableArray *lines = [NSMutableArray array];
    void (^line)(NSString *, NSString *, NSString *, double, double) =
        ^(NSString *name, NSString *qty, NSString *note, double price, double amount) {
            [lines addObject:@{@"name": name ?: @"", @"qty": qty, @"note": note ?: @"", @"price": @(price), @"amount": @(amount)}];
        };

    double total = [r[@"price"] doubleValue];
    line(@"Tiền phòng", @"1", @"", total, total);

    for (NSDictionary *s in h[@"services"]) {
        double use = [self useOf:s room:r];
        if (use <= 0) continue;
        double price = [s[@"price"] doubleValue];
        NSString *unit = s[@"unit"] ?: @"";
        NSInteger kind = [s[@"kind"] integerValue];
        if (kind == PTKindMeter) {
            double old = [self meterOf:s room:r];
            NSNumber *nv = readings[s[@"id"]];
            double now = nv ? nv.doubleValue : old;
            double used = MAX(0, now - old);
            line(s[@"name"], [NSString stringWithFormat:@"%@ %@", PTQty(used), unit],
                 [NSString stringWithFormat:@"%@ → %@", PTQty(old), PTQty(now)], price, used * price);
            total += used * price;
        } else {
            NSString *qty = kind == PTKindFixed ? PTQty(use) : [NSString stringWithFormat:@"%@ %@", PTQty(use), unit];
            line(s[@"name"], qty, @"", price, use * price);
            total += use * price;
        }
    }
    if (other > 0) { line(@"Phụ phí khác", @"1", @"", other, other); total += other; }
    if (outTotal) *outTotal = total;
    return lines;
}

- (double)previewTotalForRoom:(NSDictionary *)room house:(NSDictionary *)house readings:(NSDictionary *)readings {
    double t = 0;
    [self linesForRoom:room house:house readings:readings other:0 total:&t];
    return t;
}

- (NSMutableDictionary *)billForRoom:(NSMutableDictionary *)r house:(NSDictionary *)h
                            readings:(NSDictionary *)readings other:(double)other month:(NSString *)month {
    double total = 0;
    NSArray *lines = [self linesForRoom:r house:h readings:readings other:other total:&total];
    for (NSDictionary *s in h[@"services"]) {
        if ([s[@"kind"] integerValue] != PTKindMeter || [self useOf:s room:r] <= 0) continue;
        NSNumber *nv = readings[s[@"id"]];
        if (nv) r[@"meter"][s[@"id"]] = nv;
    }
    NSMutableDictionary *b = [@{@"id": PTID(), @"month": month, @"lines": lines, @"total": @(total),
                                @"paid": @NO, @"paidMonth": @""} mutableCopy];
    [r[@"bills"] insertObject:b atIndex:0];
    return b;
}

- (NSMutableDictionary *)makeBillForRoom:(NSMutableDictionary *)room house:(NSDictionary *)house
                                readings:(NSDictionary *)readings other:(double)other {
    NSMutableDictionary *b = [self billForRoom:room house:house readings:readings other:other month:PTMonth()];
    [self save];
    return b;
}

- (void)setBill:(NSMutableDictionary *)bill paid:(BOOL)paid {
    bill[@"paid"] = @(paid);
    bill[@"paidMonth"] = paid ? PTMonth() : @"";
    [self save];
}

- (NSString *)billText:(NSDictionary *)b room:(NSDictionary *)r house:(NSDictionary *)h {
    NSMutableString *s = [NSMutableString stringWithFormat:@"HOÁ ĐƠN THÁNG %@\n%@ - Phòng %@\n", b[@"month"], h[@"name"], r[@"name"]];
    if ([r[@"tenantName"] length]) [s appendFormat:@"Người thuê: %@\n", r[@"tenantName"]];
    [s appendString:@"\n"];
    for (NSDictionary *l in b[@"lines"]) {
        NSString *note = [l[@"note"] length] ? [NSString stringWithFormat:@" (%@)", l[@"note"]] : @"";
        [s appendFormat:@"• %@%@: %@ × %@ = %@\n", l[@"name"], note, l[@"qty"],
                        PTNumber([l[@"price"] doubleValue]), PTMoney([l[@"amount"] doubleValue])];
    }
    [s appendFormat:@"\nTỔNG CỘNG: %@\n", PTMoney([b[@"total"] doubleValue])];
    [s appendFormat:@"Trạng thái: %@", [b[@"paid"] boolValue] ? @"Đã thanh toán" : @"Chưa thanh toán"];
    return s;
}

#pragma mark - Totals

- (BOOL)isRented:(NSDictionary *)room { return [room[@"tenantName"] length] > 0; }

- (NSInteger)rentedCount:(NSDictionary *)house {
    NSInteger n = 0;
    for (NSDictionary *r in house[@"rooms"]) if ([self isRented:r]) n++;
    return n;
}

- (double)rentOfHouse:(NSDictionary *)house {
    double t = 0;
    for (NSDictionary *r in house[@"rooms"]) if ([self isRented:r]) t += [r[@"price"] doubleValue];
    return t;
}

- (double)debtOfRoom:(NSDictionary *)room {
    double t = 0;
    for (NSDictionary *b in room[@"bills"]) if (![b[@"paid"] boolValue]) t += [b[@"total"] doubleValue];
    return t;
}

- (double)debtOfHouse:(NSDictionary *)house {
    double t = 0;
    for (NSDictionary *r in house[@"rooms"]) t += [self debtOfRoom:r];
    return t;
}

- (double)collectedThisMonth { return [self collectedInMonth:PTMonth()]; }

- (BOOL)hasBillThisMonth:(NSDictionary *)room {
    NSString *m = PTMonth();
    for (NSDictionary *b in room[@"bills"]) if ([b[@"month"] isEqualToString:m]) return YES;
    return NO;
}

- (void)billTotalsForMonth:(NSString *)m paid:(double *)paid unpaid:(double *)unpaid {
    double p = 0, u = 0;
    for (NSDictionary *h in self.houses)
        for (NSDictionary *r in h[@"rooms"])
            for (NSDictionary *b in r[@"bills"])
                if ([b[@"month"] isEqualToString:m]) {
                    if ([b[@"paid"] boolValue]) p += [b[@"total"] doubleValue];
                    else u += [b[@"total"] doubleValue];
                }
    if (paid) *paid = p;
    if (unpaid) *unpaid = u;
}

- (double)collectedInMonth:(NSString *)m {
    double t = 0;
    for (NSDictionary *h in self.houses)
        for (NSDictionary *r in h[@"rooms"])
            for (NSDictionary *b in r[@"bills"])
                if ([b[@"paid"] boolValue] && [b[@"paidMonth"] isEqualToString:m]) t += [b[@"total"] doubleValue];
    return t;
}

- (NSArray<NSDictionary *> *)unpaidBills {
    NSMutableArray *out = [NSMutableArray array];
    for (NSMutableDictionary *h in self.houses)
        for (NSMutableDictionary *r in h[@"rooms"])
            for (NSMutableDictionary *b in r[@"bills"])
                if (![b[@"paid"] boolValue]) [out addObject:@{@"house": h, @"room": r, @"bill": b}];
    return out;
}

#pragma mark - Sample data

- (void)resetSample {
    self.houses = [NSMutableArray array];
    NSArray *specs = @[
        @{@"name": @"Nhà Gò Vấp", @"addr": @"Gò Vấp, TP.HCM",
          @"svc": @[@[@"Điện", @0, @3500, @"kWh", @1, @1], @[@"Nước", @0, @20000, @"m³", @1, @1],
                    @[@"Thang máy", @1, @50000, @"phòng", @1, @1], @[@"Vệ sinh chung", @1, @30000, @"phòng", @1, @1],
                    @[@"Rác", @1, @20000, @"phòng", @1, @1], @[@"Wifi", @1, @100000, @"phòng", @1, @1],
                    @[@"Xe điện (sạc)", @2, @150000, @"xe", @0, @1], @[@"Gửi xe máy", @2, @100000, @"xe", @1, @1]],
          @"rooms": @[@[@"P101", @2500000, @"Nguyễn Văn An", @"0901234567", @"01/03/2026"],
                      @[@"P102", @2500000, @"Trần Thị Bình", @"0912345678", @"15/06/2026"],
                      @[@"P103", @2200000, @"", @"", @""],
                      @[@"P201", @3000000, @"Lê Minh Châu", @"0987654321", @"10/09/2025"],
                      @[@"P202", @3000000, @"Phạm Quốc Dũng", @"0938765432", @"20/08/2026"],
                      @[@"P203", @2800000, @"", @"", @""]],
          @"unpaid": @[@"P102", @"P201"], @"ebike": @[@"P102"]},
        @{@"name": @"Nhà Thủ Đức", @"addr": @"Thủ Đức, TP.HCM",
          @"svc": @[@[@"Điện", @0, @3800, @"kWh", @1, @1], @[@"Nước", @2, @100000, @"người", @1, @2],
                    @[@"Rác", @1, @20000, @"phòng", @1, @1], @[@"Wifi", @1, @80000, @"phòng", @1, @1],
                    @[@"Gửi xe máy", @2, @100000, @"xe", @1, @1]],
          @"rooms": @[@[@"A1", @2300000, @"Võ Thị Cúc", @"0905111222", @"05/01/2026"],
                      @[@"A2", @2300000, @"Đặng Văn Đức", @"0905222333", @"12/02/2026"],
                      @[@"A3", @2300000, @"Bùi Thị Hà", @"0905333444", @"01/04/2026"],
                      @[@"A4", @2300000, @"Hồ Văn Khoa", @"0905444555", @"18/05/2026"],
                      @[@"A5", @2300000, @"Ngô Thị Lan", @"0905555666", @"02/07/2026"],
                      @[@"A6", @2300000, @"Đỗ Minh Nhật", @"0905666777", @"09/08/2026"],
                      @[@"A7", @2300000, @"Huỳnh Thị Oanh", @"0905777888", @"21/09/2026"],
                      @[@"A8", @2300000, @"", @"", @""]],
          @"unpaid": @[@"A3"], @"ebike": @[]},
        @{@"name": @"Nhà Bình Thạnh", @"addr": @"Bình Thạnh, TP.HCM",
          @"svc": @[@[@"Điện", @0, @4000, @"kWh", @1, @1], @[@"Nước", @0, @25000, @"m³", @1, @1],
                    @[@"Thang máy", @1, @80000, @"phòng", @1, @1], @[@"Vệ sinh chung", @1, @50000, @"phòng", @1, @1],
                    @[@"Wifi", @1, @100000, @"phòng", @1, @1], @[@"Xe điện (sạc)", @2, @200000, @"xe", @0, @1]],
          @"rooms": @[@[@"101", @3500000, @"Mai Văn Phúc", @"0906111222", @"01/12/2025"],
                      @[@"102", @3500000, @"Lý Thị Quyên", @"0906222333", @"15/03/2026"],
                      @[@"201", @3500000, @"Tạ Minh Sơn", @"0906333444", @"10/06/2026"],
                      @[@"202", @3500000, @"Châu Thị Trang", @"0906444555", @"01/10/2026"]],
          @"unpaid": @[], @"ebike": @[@"201"]},
    ];

    NSString *now = PTMonth();
    for (NSDictionary *sp in specs) {
        NSMutableDictionary *h = [@{@"id": PTID(), @"name": sp[@"name"], @"address": sp[@"addr"],
                                    @"services": [NSMutableArray array], @"rooms": [NSMutableArray array]} mutableCopy];
        for (NSArray *v in sp[@"svc"])
            [h[@"services"] addObject:[self newService:v[0] kind:[v[1] integerValue] price:[v[2] doubleValue]
                                                  unit:v[3] autoAdd:[v[4] boolValue] defQty:[v[5] doubleValue]]];
        NSInteger i = 0;
        for (NSArray *v in sp[@"rooms"]) {
            NSMutableDictionary *r = [self addRoomTo:h name:v[0] price:[v[1] doubleValue]];
            r[@"tenantName"] = v[2]; r[@"tenantPhone"] = v[3]; r[@"tenantStart"] = v[4];

            NSMutableDictionary *readings = [NSMutableDictionary dictionary];
            for (NSDictionary *s in h[@"services"]) {
                if ([sp[@"ebike"] containsObject:v[0]] && [s[@"name"] hasPrefix:@"Xe điện"]) [self setUse:s room:r on:YES];
                if ([s[@"kind"] integerValue] != PTKindMeter) continue;
                BOOL elec = [s[@"unit"] isEqualToString:@"kWh"];
                double start = elec ? 500 + i * 137 : 30 + i * 7;
                r[@"meter"][s[@"id"]] = @(start);
                readings[s[@"id"]] = @(start + (elec ? 95 + i * 6 : 4 + i % 3));
            }
            if ([v[2] length]) {
                // three months of history; last month may be unpaid
                NSMutableDictionary *starts = [NSMutableDictionary dictionary], *steps = [NSMutableDictionary dictionary];
                for (NSString *sid in readings) {
                    double start = [r[@"meter"][sid] doubleValue];
                    double step = [readings[sid] doubleValue] - start;
                    starts[sid] = @(start); steps[sid] = @(step);
                    r[@"meter"][sid] = @(start - 2 * step);
                }
                for (NSInteger back = 3; back >= 1; back--) {
                    NSMutableDictionary *rd = [NSMutableDictionary dictionary];
                    for (NSString *sid in readings)
                        rd[sid] = @([starts[sid] doubleValue] + [steps[sid] doubleValue] * (2 - back) + (back == 2 && [steps[sid] doubleValue] > 20 ? 6 : 0));
                    NSString *month = PTMonthOffset(-back);
                    NSMutableDictionary *b = [self billForRoom:r house:h readings:rd other:0 month:month];
                    BOOL unpaid = back == 1 && [sp[@"unpaid"] containsObject:v[0]];
                    if (!unpaid) { b[@"paid"] = @YES; b[@"paidMonth"] = back == 1 ? now : PTMonthOffset(-back + 1); }
                }
            }
            i++;
        }
        [self.houses addObject:h];
    }
    [self save];
}

@end
