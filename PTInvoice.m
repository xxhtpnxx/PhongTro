#import "PTInvoice.h"
#import "PTUtil.h"
#import <CoreImage/CoreImage.h>

#pragma mark - Bank settings

NSArray<NSArray<NSString *> *> *PTBanks(void) {
    return @[
        @[@"Vietcombank", @"970436"], @[@"VietinBank", @"970415"], @[@"BIDV", @"970418"],
        @[@"Agribank", @"970405"], @[@"Techcombank", @"970407"], @[@"MB Bank", @"970422"],
        @[@"ACB", @"970416"], @[@"VPBank", @"970432"], @[@"TPBank", @"970423"],
        @[@"Sacombank", @"970403"], @[@"VIB", @"970441"], @[@"HDBank", @"970437"],
        @[@"SHB", @"970443"], @[@"MSB", @"970426"], @[@"OCB", @"970448"],
        @[@"SeABank", @"970440"], @[@"Eximbank", @"970431"], @[@"LPBank", @"970449"],
        @[@"Nam A Bank", @"970428"], @[@"Bac A Bank", @"970409"],
    ];
}

static NSString *PTDef(NSString *k) { return [NSUserDefaults.standardUserDefaults stringForKey:k] ?: @""; }
NSString *PTBankName(void)    { return PTDef(@"bankName"); }
NSString *PTBankBin(void)     { return PTDef(@"bankBin"); }
NSString *PTBankAccount(void) { return PTDef(@"bankAcc"); }
NSString *PTBankOwner(void)   { return PTDef(@"bankOwner"); }
NSInteger PTDueDay(void) {
    NSInteger d = [NSUserDefaults.standardUserDefaults integerForKey:@"dueDay"];
    return d >= 1 && d <= 28 ? d : 5;
}
BOOL PTBankReady(void) { return PTBankBin().length && PTBankAccount().length; }

#pragma mark - Text helpers

NSString *PTAscii(NSString *s) {
    NSString *t = [s ?: @"" stringByApplyingTransform:NSStringTransformStripDiacritics reverse:NO] ?: @"";
    t = [[t stringByReplacingOccurrencesOfString:@"đ" withString:@"d"] stringByReplacingOccurrencesOfString:@"Đ" withString:@"D"];
    NSCharacterSet *bad = [[NSCharacterSet characterSetWithCharactersInString:
        @"ABCDEFGHIJKLMNOPQRSTUVWXYZabcdefghijklmnopqrstuvwxyz0123456789 "] invertedSet];
    return [[t componentsSeparatedByCharactersInSet:bad] componentsJoinedByString:@""];
}

NSString *PTDueDate(NSString *month) {
    NSDateFormatter *inFmt = [NSDateFormatter new];
    inFmt.dateFormat = @"MM/yyyy";
    NSDate *d = [inFmt dateFromString:month ?: @""];
    if (!d) return @"";
    NSCalendar *cal = NSCalendar.currentCalendar;
    NSDate *next = [cal dateByAddingUnit:NSCalendarUnitMonth value:1 toDate:d options:0];
    NSDateComponents *c = [cal components:NSCalendarUnitYear | NSCalendarUnitMonth fromDate:next];
    c.day = PTDueDay();
    NSDateFormatter *out = [NSDateFormatter new];
    out.dateFormat = @"dd/MM/yyyy";
    return [out stringFromDate:[cal dateFromComponents:c]];
}

NSString *PTTransferNote(NSDictionary *bill, NSDictionary *room) {
    NSString *m = [bill[@"month"] componentsSeparatedByString:@"/"].firstObject ?: @"";
    NSString *n = [NSString stringWithFormat:@"%@ T%@", PTAscii(room[@"name"]), m];
    return n.length > 25 ? [n substringToIndex:25] : n;
}

#pragma mark - VietQR (EMVCo merchant-presented QR, NAPAS 247)

static NSString *TLV(NSString *tag, NSString *value) {
    return [NSString stringWithFormat:@"%@%02lu%@", tag, (unsigned long)value.length, value];
}

static NSString *CRC16(NSString *s) {
    const char *b = s.UTF8String;
    uint16_t crc = 0xFFFF;
    for (size_t i = 0; b[i]; i++) {
        crc ^= (uint16_t)((uint8_t)b[i]) << 8;
        for (int j = 0; j < 8; j++) crc = (crc & 0x8000) ? (uint16_t)((crc << 1) ^ 0x1021) : (uint16_t)(crc << 1);
    }
    return [NSString stringWithFormat:@"%04X", crc];
}

NSString *PTVietQR(double amount, NSString *note) {
    if (!PTBankReady()) return nil;
    NSString *beneficiary = [TLV(@"00", PTBankBin()) stringByAppendingString:TLV(@"01", PTBankAccount())];
    NSString *merchant = [NSString stringWithFormat:@"%@%@%@", TLV(@"00", @"A000000727"), TLV(@"01", beneficiary), TLV(@"02", @"QRIBFTTA")];
    NSMutableString *p = [NSMutableString string];
    [p appendString:TLV(@"00", @"01")];
    [p appendString:TLV(@"01", amount > 0 ? @"12" : @"11")];
    [p appendString:TLV(@"38", merchant)];
    [p appendString:TLV(@"53", @"704")];
    if (amount > 0) [p appendString:TLV(@"54", [NSString stringWithFormat:@"%.0f", round(amount)])];
    [p appendString:TLV(@"58", @"VN")];
    NSString *n = PTAscii(note);
    if (n.length) [p appendString:TLV(@"62", TLV(@"08", n))];
    [p appendString:@"6304"];
    [p appendString:CRC16(p)];
    return p;
}

UIImage *PTQRImage(NSString *payload, CGFloat side) {
    if (!payload.length) return nil;
    CIFilter *f = [CIFilter filterWithName:@"CIQRCodeGenerator"];
    [f setValue:[payload dataUsingEncoding:NSUTF8StringEncoding] forKey:@"inputMessage"];
    [f setValue:@"M" forKey:@"inputCorrectionLevel"];
    CIImage *ci = f.outputImage;
    if (!ci) return nil;
    CGFloat sc = ceil(side / ci.extent.size.width);
    ci = [ci imageByApplyingTransform:CGAffineTransformMakeScale(sc, sc)];
    CGImageRef cg = [[CIContext contextWithOptions:nil] createCGImage:ci fromRect:ci.extent];
    if (!cg) return nil;
    UIImage *img = [UIImage imageWithCGImage:cg];
    CGImageRelease(cg);
    return img;
}

#pragma mark - Invoice image

static UIColor *Hex(uint32_t v) {
    return [UIColor colorWithRed:((v >> 16) & 0xff) / 255.0 green:((v >> 8) & 0xff) / 255.0 blue:(v & 0xff) / 255.0 alpha:1];
}

static void Draw(NSString *s, CGRect r, UIFont *f, UIColor *c, NSTextAlignment a) {
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
    ps.alignment = a;
    ps.lineBreakMode = NSLineBreakByTruncatingTail;
    [s ?: @"" drawInRect:r withAttributes:@{NSFontAttributeName: f, NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: ps}];
}

UIImage *PTInvoiceImage(NSDictionary *b, NSDictionary *r, NSDictionary *h) {
    NSArray *lines = b[@"lines"];
    BOOL bank = PTBankReady();
    CGFloat W = 390, pad = 16, rowH = 30;
    CGFloat H = 78 + 34 + 30 + lines.count * rowH + 14 + 50 + (bank ? 150 : 18);

    UIColor *tint = Hex(0x0a8570), *tintS = Hex(0xe2f3ef), *ink = Hex(0x111111), *sub = Hex(0x6b6b70),
            *line = Hex(0xececf0), *zebra = Hex(0xf7f8fa);
    UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat defaultFormat];
    fmt.scale = 3;
    fmt.opaque = YES;
    UIGraphicsImageRenderer *rd = [[UIGraphicsImageRenderer alloc] initWithSize:CGSizeMake(W, H) format:fmt];

    return [rd imageWithActions:^(UIGraphicsImageRendererContext *ctx) {
        [UIColor.whiteColor setFill];
        UIRectFill(CGRectMake(0, 0, W, H));

        // Header band
        [tint setFill];
        UIRectFill(CGRectMake(0, 0, W, 78));
        NSString *top = [[NSString stringWithFormat:@"%@ · HOÁ ĐƠN TIỀN PHÒNG", h[@"name"]] uppercaseString];
        Draw(top, CGRectMake(pad, 14, W - 2 * pad, 16), [UIFont systemFontOfSize:12 weight:UIFontWeightSemibold],
             [UIColor colorWithWhite:1 alpha:0.85], NSTextAlignmentLeft);
        Draw([NSString stringWithFormat:@"Phòng %@ · Tháng %@", r[@"name"], b[@"month"]], CGRectMake(pad, 34, W - 2 * pad, 28),
             [UIFont systemFontOfSize:21 weight:UIFontWeightBold], UIColor.whiteColor, NSTextAlignmentLeft);

        // Tenant + due date
        CGFloat y = 88;
        NSString *who = [r[@"tenantName"] length] ? r[@"tenantName"] : @"—";
        Draw([@"Người thuê: " stringByAppendingString:who], CGRectMake(pad, y, W * 0.6, 18),
             [UIFont systemFontOfSize:13 weight:UIFontWeightSemibold], ink, NSTextAlignmentLeft);
        Draw([@"Hạn: " stringByAppendingString:PTDueDate(b[@"month"])], CGRectMake(W * 0.55, y, W * 0.45 - pad, 18),
             [UIFont systemFontOfSize:13], sub, NSTextAlignmentRight);
        y += 24;

        // Table
        CGFloat tx = pad - 4, tw = W - 2 * (pad - 4);
        [tint setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(tx, y, tw, 28) byRoundingCorners:UIRectCornerTopLeft | UIRectCornerTopRight
                                     cornerRadii:CGSizeMake(8, 8)] fill];
        UIFont *hf = [UIFont systemFontOfSize:12 weight:UIFontWeightBold];
        Draw(@"Khoản", CGRectMake(tx + 10, y + 7, 160, 16), hf, UIColor.whiteColor, NSTextAlignmentLeft);
        Draw(@"SL", CGRectMake(tx + 170, y + 7, 90, 16), hf, UIColor.whiteColor, NSTextAlignmentLeft);
        Draw(@"Thành tiền", CGRectMake(tx + tw - 130, y + 7, 120, 16), hf, UIColor.whiteColor, NSTextAlignmentRight);
        y += 28;
        UIFont *bf = [UIFont systemFontOfSize:14];
        for (NSUInteger i = 0; i < lines.count; i++) {
            NSDictionary *l = lines[i];
            if (i % 2 == 1) { [zebra setFill]; UIRectFill(CGRectMake(tx, y, tw, rowH)); }
            [line setFill];
            UIRectFill(CGRectMake(tx, y + rowH - 1, tw, 1));
            Draw(l[@"name"], CGRectMake(tx + 10, y + 6, 158, 18), bf, ink, NSTextAlignmentLeft);
            Draw(l[@"qty"], CGRectMake(tx + 170, y + 6, 90, 18), [UIFont systemFontOfSize:13], sub, NSTextAlignmentLeft);
            Draw(PTNumber([l[@"amount"] doubleValue]), CGRectMake(tx + tw - 130, y + 6, 120, 18),
                 [UIFont monospacedDigitSystemFontOfSize:14 weight:UIFontWeightRegular], ink, NSTextAlignmentRight);
            y += rowH;
        }

        // Total
        y += 10;
        [tintS setFill];
        [[UIBezierPath bezierPathWithRoundedRect:CGRectMake(tx, y, tw, 46) cornerRadius:10] fill];
        Draw(@"TỔNG CỘNG", CGRectMake(tx + 12, y + 12, 150, 22), [UIFont systemFontOfSize:16 weight:UIFontWeightHeavy], tint, NSTextAlignmentLeft);
        Draw(PTMoney([b[@"total"] doubleValue]), CGRectMake(tx + tw - 212, y + 11, 200, 24),
             [UIFont monospacedDigitSystemFontOfSize:19 weight:UIFontWeightHeavy], tint, NSTextAlignmentRight);
        y += 46 + 14;

        // VietQR
        if (bank) {
            NSString *note = PTTransferNote(b, r);
            UIImage *qr = PTQRImage(PTVietQR([b[@"total"] doubleValue], note), 360);
            CGRect qrr = CGRectMake(pad, y, 124, 124);
            [line setStroke];
            [[UIBezierPath bezierPathWithRoundedRect:CGRectInset(qrr, -1, -1) cornerRadius:8] stroke];
            CGContextSetInterpolationQuality(ctx.CGContext, kCGInterpolationNone);
            [qr drawInRect:CGRectInset(qrr, 5, 5)];
            CGFloat x = pad + 138, w = W - x - pad;
            Draw(@"Quét mã để chuyển khoản", CGRectMake(x, y + 6, w, 18), [UIFont systemFontOfSize:14 weight:UIFontWeightBold], ink, NSTextAlignmentLeft);
            UIFont *sf = [UIFont systemFontOfSize:13];
            Draw([@"Ngân hàng: " stringByAppendingString:PTBankName()], CGRectMake(x, y + 30, w, 17), sf, sub, NSTextAlignmentLeft);
            Draw([@"STK: " stringByAppendingString:PTBankAccount()], CGRectMake(x, y + 50, w, 17), sf, sub, NSTextAlignmentLeft);
            Draw([@"Chủ TK: " stringByAppendingString:PTBankOwner()], CGRectMake(x, y + 70, w, 17), sf, sub, NSTextAlignmentLeft);
            Draw([@"Nội dung: " stringByAppendingString:note], CGRectMake(x, y + 92, w, 18),
                 [UIFont systemFontOfSize:13.5 weight:UIFontWeightBold], ink, NSTextAlignmentLeft);
        }
    }];
}
