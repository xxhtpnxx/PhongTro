#import "PTGrid.h"
#import "PTUtil.h"

@interface PTCol ()
- (BOOL)multiline;
- (NSAttributedString *)attrForStyle:(PTRowStyle)st;
@end

#pragma mark - PTCol

@implementation PTCol

+ (instancetype)t:(NSString *)text {
    PTCol *c = [self new];
    c.text = text ?: @"";
    c.align = NSTextAlignmentNatural;
    return c;
}
- (instancetype)w:(CGFloat)width       { self.width = width; return self; }
- (instancetype)right                  { self.align = NSTextAlignmentRight; return self; }
- (instancetype)center                 { self.align = NSTextAlignmentCenter; return self; }
- (instancetype)b                      { self.bold = YES; return self; }
- (instancetype)c:(UIColor *)color     { self.color = color; return self; }
- (instancetype)s:(NSString *)sub      { self.sub = sub; return self; }
- (instancetype)cap:(NSString *)cap    { self.caption = cap; return self; }
- (instancetype)dot:(UIColor *)color   { self.dotColor = color; return self; }
- (instancetype)sz:(CGFloat)size       { self.size = size; return self; }
- (instancetype)pill:(UIColor *)color  { self.pillColor = color; self.pillRadius = -1; return self; }
- (instancetype)tag:(UIColor *)color   { self.pillColor = color; self.pillRadius = 7; return self; }

- (BOOL)multiline { return !self.pillColor && (self.sub.length || self.caption.length || self.width <= 0); }

- (NSAttributedString *)attrForStyle:(PTRowStyle)st {
    NSMutableParagraphStyle *ps = [NSMutableParagraphStyle new];
    ps.alignment = self.align;
    ps.lineBreakMode = NSLineBreakByWordWrapping;

    UIColor *fg = self.color ?: UIColor.labelColor;
    UIColor *subc = UIColor.secondaryLabelColor;
    if (st == PTRowAccent) { fg = UIColor.whiteColor; subc = [UIColor colorWithWhite:1 alpha:0.8]; }

    NSMutableAttributedString *s = [NSMutableAttributedString new];
    void (^add)(NSString *, UIFont *, UIColor *) = ^(NSString *t, UIFont *f, UIColor *c) {
        [s appendAttributedString:[[NSAttributedString alloc] initWithString:t attributes:@{
            NSFontAttributeName: f, NSForegroundColorAttributeName: c, NSParagraphStyleAttributeName: ps}]];
    };

    if (st == PTRowHeader) {
        add(self.text, [UIFont systemFontOfSize:13 weight:UIFontWeightBold], UIColor.whiteColor);
        return s;
    }
    if (self.pillColor) {
        ps.alignment = NSTextAlignmentCenter;
        add(self.text, [UIFont systemFontOfSize:self.pillRadius < 0 ? 12.5 : 13.5 weight:UIFontWeightBold], self.pillColor);
        return s;
    }
    if (self.caption.length) add([self.caption stringByAppendingString:@"\n"], [UIFont systemFontOfSize:12], subc);
    if (self.dotColor) add(@"● ", [UIFont systemFontOfSize:11], self.dotColor);

    CGFloat size = self.size > 0 ? self.size : self.caption.length ? 17 : st == PTRowButton ? 16 : 14.5;
    BOOL bold = self.bold || st == PTRowTotal || st == PTRowAccent || st == PTRowButton;
    add(self.text, [UIFont systemFontOfSize:size weight:bold ? UIFontWeightSemibold : UIFontWeightRegular], fg);

    if (self.sub.length) add([@"\n" stringByAppendingString:self.sub], [UIFont systemFontOfSize:12], subc);
    return s;
}

@end

#pragma mark - PTRow / PTSection

@implementation PTRow

+ (instancetype)cols:(NSArray<PTCol *> *)cols {
    PTRow *r = [self new];
    r.cols = cols;
    r.height = 52;
    return r;
}
+ (instancetype)header:(NSArray<PTCol *> *)cols { return [[[self cols:cols] as:PTRowHeader] h:40]; }

+ (instancetype)button:(NSString *)title color:(UIColor *)color tap:(void (^)(UIView *))tap {
    return [[[[self cols:@[[[[PTCol t:title] center] c:color]]] as:PTRowButton] h:48] onTap:tap];
}

+ (instancetype)field:(NSString *)label value:(NSString *)value tap:(void (^)(UIView *))tap {
    PTRow *r = [[self cols:@[[[[PTCol t:label] w:136] c:UIColor.secondaryLabelColor], [[PTCol t:value] right]]] h:48];
    r.tap = tap;
    return r;
}

+ (instancetype)note:(NSString *)text {
    return [[self cols:@[[[PTCol t:text] c:UIColor.secondaryLabelColor]]] h:48];
}

+ (instancetype)control:(UIView *)view height:(CGFloat)height boxed:(BOOL)boxed {
    PTRow *r = [self new];
    r.control = view;
    r.height = height;
    r.boxed = boxed;
    return r;
}

- (instancetype)as:(PTRowStyle)style            { self.style = style; return self; }
- (instancetype)h:(CGFloat)height               { self.height = height; return self; }
- (instancetype)onTap:(void (^)(UIView *))tap   { self.tap = tap; return self; }
- (instancetype)onDelete:(void (^)(void))del    { self.del = del; return self; }

@end

@implementation PTSection
+ (instancetype)title:(NSString *)title rows:(NSArray<PTRow *> *)rows {
    PTSection *s = [self new];
    s.title = title;
    s.rows = rows;
    return s;
}
- (instancetype)foot:(NSString *)footer { self.footer = footer; return self; }
@end

#pragma mark - Cells

// A row of the ruled table: a bordered box split by vertical rules.
// Rows overlap by one hairline so neighbouring borders merge into one line.
@interface PTGridCell : UITableViewCell
- (void)setRow:(PTRow *)row pos:(NSInteger)pos zebra:(BOOL)zebra;   // pos bit 1 = first, bit 2 = last
@end

@implementation PTGridCell {
    UIView *_box;
    NSMutableArray<UILabel *> *_labels;
    NSMutableArray<UIView *> *_rules;
    PTRow *_row;
    NSInteger _pos;
    BOOL _zebra;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.backgroundColor = UIColor.clearColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        self.clipsToBounds = NO;
        self.contentView.clipsToBounds = NO;
        _box = [UIView new];
        _box.clipsToBounds = YES;
        _box.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale;
        _box.layer.cornerCurve = kCACornerCurveContinuous;
        [self.contentView addSubview:_box];
        _labels = [NSMutableArray array];
        _rules = [NSMutableArray array];
    }
    return self;
}

- (UIColor *)baseColor {
    switch (_row.style) {
        case PTRowHeader:
        case PTRowAccent: return PTTint();
        case PTRowTotal:  return PTHeadBG();
        default:          return _zebra ? PTZebra() : UIColor.secondarySystemGroupedBackgroundColor;
    }
}

- (void)setRow:(PTRow *)row pos:(NSInteger)pos zebra:(BOOL)zebra {
    _row = row;
    _pos = pos;
    _zebra = zebra;
    NSUInteger n = row.cols.count;
    while (_labels.count < n) {
        UILabel *l = [UILabel new];
        l.opaque = NO;
        l.backgroundColor = UIColor.clearColor;
        l.lineBreakMode = NSLineBreakByTruncatingTail;
        l.minimumScaleFactor = 0.7;
        [_box addSubview:l];
        [_labels addObject:l];
        UIView *rule = [UIView new];
        [_box addSubview:rule];
        [_rules addObject:rule];
    }
    for (NSUInteger i = 0; i < _labels.count; i++) {
        UILabel *l = _labels[i];
        l.hidden = i >= n;
        _rules[i].hidden = i + 1 >= n;
        if (i >= n) continue;
        PTCol *c = row.cols[i];
        BOOL multi = [c multiline];
        l.numberOfLines = multi ? 3 : 1;
        l.adjustsFontSizeToFitWidth = !multi;
        l.attributedText = [c attrForStyle:row.style];
        l.opaque = NO;
        l.backgroundColor = c.pillColor ? [c.pillColor colorWithAlphaComponent:0.16] : UIColor.clearColor;
        l.layer.masksToBounds = c.pillColor != nil;
    }
    _box.backgroundColor = [self baseColor];
    [self updateLineColors];
    [self setNeedsLayout];
}

- (void)updateLineColors {
    UIColor *line = UIColor.opaqueSeparatorColor;
    _box.layer.borderColor = [line resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    UIColor *rule = _row.style == PTRowHeader || _row.style == PTRowAccent
        ? [UIColor colorWithWhite:1 alpha:0.28] : UIColor.separatorColor;
    for (UIView *v in _rules) v.backgroundColor = rule;
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    [self updateLineColors];
}

- (void)setHighlighted:(BOOL)highlighted animated:(BOOL)animated {
    [super setHighlighted:highlighted animated:animated];
    if (!_row.tap) return;
    _box.backgroundColor = highlighted ? UIColor.systemGray5Color : [self baseColor];
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGFloat hair = 1.0 / UIScreen.mainScreen.scale;
    CGSize size = self.contentView.bounds.size;
    BOOL first = (_pos & 1) != 0, last = (_pos & 2) != 0;

    CGRect r = CGRectMake(16, first ? 0 : -hair, size.width - 32, size.height + (first ? 0 : hair));
    _box.frame = r;
    CACornerMask mask = 0;
    if (first) mask |= kCALayerMinXMinYCorner | kCALayerMaxXMinYCorner;
    if (last)  mask |= kCALayerMinXMaxYCorner | kCALayerMaxXMaxYCorner;
    _box.layer.cornerRadius = mask ? 12 : 0;
    if (mask) _box.layer.maskedCorners = mask;

    NSUInteger n = _row.cols.count;
    CGFloat fixed = 0;
    NSInteger flex = 0;
    for (PTCol *c in _row.cols) { if (c.width > 0) fixed += c.width; else flex++; }
    CGFloat flexW = flex ? MAX(0, (r.size.width - fixed) / flex) : 0;

    CGFloat x = 0;
    for (NSUInteger i = 0; i < n; i++) {
        PTCol *c = _row.cols[i];
        CGFloat w = c.width > 0 ? c.width : flexW;
        if (i == n - 1) w = r.size.width - x;
        CGRect cell = CGRectMake(x + 9, 2, MAX(0, w - 18), r.size.height - 4);
        if (c.pillColor) {
            // Size the label to its text and place it like a badge inside the cell
            CGSize t = [_labels[i] sizeThatFits:CGSizeMake(CGFLOAT_MAX, 40)];
            CGFloat pw = MIN(cell.size.width, ceil(t.width) + (c.pillRadius < 0 ? 18 : 14));
            CGFloat ph = ceil(t.height) + 8;
            CGFloat px = c.align == NSTextAlignmentRight ? CGRectGetMaxX(cell) - pw
                       : c.align == NSTextAlignmentCenter ? CGRectGetMidX(cell) - pw / 2 : cell.origin.x;
            _labels[i].frame = CGRectMake(px, CGRectGetMidY(cell) - ph / 2, pw, ph);
            _labels[i].layer.cornerRadius = c.pillRadius < 0 ? ph / 2 : c.pillRadius;
        } else {
            _labels[i].frame = cell;
            _labels[i].layer.cornerRadius = 0;
        }
        x += w;
        if (i + 1 < n) _rules[i].frame = CGRectMake(x, 0, hair, r.size.height);
    }
}

@end

// Hosts a native control (segmented control, chips, switch row).
@interface PTCtlCell : UITableViewCell
- (void)setControl:(UIView *)ctl boxed:(BOOL)boxed;
@end

@implementation PTCtlCell {
    UIView *_box, *_ctl;
    BOOL _boxed;
}

- (instancetype)initWithStyle:(UITableViewCellStyle)style reuseIdentifier:(NSString *)rid {
    if ((self = [super initWithStyle:style reuseIdentifier:rid])) {
        self.backgroundColor = UIColor.clearColor;
        self.selectionStyle = UITableViewCellSelectionStyleNone;
        _box = [UIView new];
        _box.backgroundColor = UIColor.secondarySystemGroupedBackgroundColor;
        _box.layer.cornerRadius = 12;
        _box.layer.cornerCurve = kCACornerCurveContinuous;
        _box.layer.borderWidth = 1.0 / UIScreen.mainScreen.scale;
        [self.contentView addSubview:_box];
    }
    return self;
}

- (void)setControl:(UIView *)ctl boxed:(BOOL)boxed {
    if (_ctl != ctl) {
        if (_ctl.superview == self.contentView) [_ctl removeFromSuperview];
        _ctl = ctl;
    }
    if (ctl.superview != self.contentView) [self.contentView addSubview:ctl];
    _boxed = boxed;
    _box.hidden = !boxed;
    _box.layer.borderColor = [UIColor.opaqueSeparatorColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
    [self setNeedsLayout];
}

- (void)traitCollectionDidChange:(UITraitCollection *)previous {
    [super traitCollectionDidChange:previous];
    _box.layer.borderColor = [UIColor.opaqueSeparatorColor resolvedColorWithTraitCollection:self.traitCollection].CGColor;
}

- (void)layoutSubviews {
    [super layoutSubviews];
    CGSize size = self.contentView.bounds.size;
    CGRect r = CGRectMake(16, 4, size.width - 32, size.height - 8);
    _box.frame = r;
    if (_ctl.superview == self.contentView) _ctl.frame = _boxed ? CGRectInset(r, 14, 0) : r;
}

@end

#pragma mark - PTTableVC

@implementation PTTableVC

- (instancetype)init { return [super initWithStyle:UITableViewStyleGrouped]; }

- (void)viewDidLoad {
    [super viewDidLoad];
    self.tableView.separatorStyle = UITableViewCellSeparatorStyleNone;
    self.tableView.backgroundColor = UIColor.systemGroupedBackgroundColor;
    [self.tableView registerClass:PTGridCell.class forCellReuseIdentifier:@"g"];
    [self.tableView registerClass:PTCtlCell.class forCellReuseIdentifier:@"c"];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    [self reload];
}

- (NSArray<PTSection *> *)buildSections { return @[]; }

- (void)reload {
    self.sections = [self buildSections];
    [self.tableView reloadData];
    PTRefreshBadge(self);
}

- (PTRow *)rowAt:(NSIndexPath *)ip { return self.sections[ip.section].rows[ip.row]; }

- (NSInteger)numberOfSectionsInTableView:(UITableView *)tv { return (NSInteger)self.sections.count; }

- (NSInteger)tableView:(UITableView *)tv numberOfRowsInSection:(NSInteger)s {
    return (NSInteger)self.sections[s].rows.count;
}

- (NSString *)tableView:(UITableView *)tv titleForHeaderInSection:(NSInteger)s { return self.sections[s].title; }
- (NSString *)tableView:(UITableView *)tv titleForFooterInSection:(NSInteger)s { return self.sections[s].footer; }

- (UITableViewCell *)tableView:(UITableView *)tv cellForRowAtIndexPath:(NSIndexPath *)ip {
    PTRow *r = [self rowAt:ip];
    if (r.control) {
        PTCtlCell *c = [tv dequeueReusableCellWithIdentifier:@"c" forIndexPath:ip];
        [c setControl:r.control boxed:r.boxed];
        return c;
    }
    PTGridCell *c = [tv dequeueReusableCellWithIdentifier:@"g" forIndexPath:ip];
    NSArray<PTRow *> *rows = self.sections[ip.section].rows;
    NSInteger n = (NSInteger)rows.count;
    BOOL table = rows.firstObject.style == PTRowHeader;
    [c setRow:r pos:(ip.row == 0 ? 1 : 0) | (ip.row == n - 1 ? 2 : 0) zebra:table && ip.row > 0 && ip.row % 2 == 0];
    return c;
}

- (CGFloat)tableView:(UITableView *)tv heightForRowAtIndexPath:(NSIndexPath *)ip { return [self rowAt:ip].height; }

- (BOOL)tableView:(UITableView *)tv shouldHighlightRowAtIndexPath:(NSIndexPath *)ip { return [self rowAt:ip].tap != nil; }

- (void)tableView:(UITableView *)tv didSelectRowAtIndexPath:(NSIndexPath *)ip {
    [tv deselectRowAtIndexPath:ip animated:YES];
    PTRow *r = [self rowAt:ip];
    if (r.tap) r.tap([tv cellForRowAtIndexPath:ip]);
}

- (UISwipeActionsConfiguration *)tableView:(UITableView *)tv trailingSwipeActionsConfigurationForRowAtIndexPath:(NSIndexPath *)ip {
    PTRow *r = [self rowAt:ip];
    if (!r.del) return nil;
    void (^del)(void) = r.del;
    UIContextualAction *a = [UIContextualAction contextualActionWithStyle:UIContextualActionStyleDestructive title:@"Xoá"
        handler:^(UIContextualAction *action, UIView *view, void (^done)(BOOL)) {
            done(YES);
            del();
        }];
    return [UISwipeActionsConfiguration configurationWithActions:@[a]];
}

@end
