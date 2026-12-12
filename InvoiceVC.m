#import "PTControllers.h"
#import "PTInvoice.h"

// Shows the rendered invoice picture and shares it (Zalo, Messenger, Lưu hình ảnh…)
@implementation InvoiceVC {
    NSDictionary *_h, *_r, *_b;
    UIImage *_img;
    UIScrollView *_scroll;
    UIImageView *_iv;
    UILabel *_warn;
    UIButton *_share;
}

- (instancetype)initWithHouse:(NSDictionary *)house room:(NSDictionary *)room bill:(NSDictionary *)bill {
    if ((self = [super init])) { _h = house; _r = room; _b = bill; }
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Ảnh hoá đơn";
    self.navigationItem.largeTitleDisplayMode = UINavigationItemLargeTitleDisplayModeNever;
    self.view.backgroundColor = UIColor.systemGroupedBackgroundColor;
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAction
                                                                                           target:self action:@selector(share:)];
    _scroll = [UIScrollView new];
    [self.view addSubview:_scroll];

    _warn = [UILabel new];
    _warn.numberOfLines = 0;
    _warn.font = [UIFont systemFontOfSize:13];
    _warn.textColor = UIColor.systemOrangeColor;
    _warn.text = @"Chưa có tài khoản ngân hàng nên ảnh chưa có mã QR. Thêm trong Cài đặt → Tài khoản nhận tiền.";
    [_scroll addSubview:_warn];

    _iv = [UIImageView new];
    _iv.contentMode = UIViewContentModeScaleAspectFit;
    _iv.layer.cornerRadius = 16;
    _iv.layer.masksToBounds = YES;
    [_scroll addSubview:_iv];

    _share = [UIButton buttonWithType:UIButtonTypeSystem];
    [_share setTitle:@"Gửi / Lưu ảnh…" forState:UIControlStateNormal];
    _share.titleLabel.font = [UIFont systemFontOfSize:17 weight:UIFontWeightBold];
    [_share setTitleColor:UIColor.whiteColor forState:UIControlStateNormal];
    _share.backgroundColor = PTTint();
    _share.layer.cornerRadius = 12;
    [_share addTarget:self action:@selector(share:) forControlEvents:UIControlEventTouchUpInside];
    [_scroll addSubview:_share];
}

- (void)viewWillAppear:(BOOL)animated {
    [super viewWillAppear:animated];
    _img = PTInvoiceImage(_b, _r, _h);
    _iv.image = _img;
    _warn.hidden = PTBankReady();
    [self.view setNeedsLayout];
}

- (void)viewDidLayoutSubviews {
    [super viewDidLayoutSubviews];
    _scroll.frame = self.view.bounds;
    CGFloat W = self.view.bounds.size.width, pad = 16, y = 12;
    if (!_warn.hidden) {
        CGSize s = [_warn sizeThatFits:CGSizeMake(W - 2 * pad, CGFLOAT_MAX)];
        _warn.frame = CGRectMake(pad, y, W - 2 * pad, s.height);
        y += s.height + 10;
    }
    CGFloat iw = MIN(W - 2 * pad, 430);
    CGFloat ih = _img ? iw * _img.size.height / _img.size.width : 0;
    _iv.frame = CGRectMake((W - iw) / 2, y, iw, ih);
    y += ih + 16;
    _share.frame = CGRectMake(pad, y, W - 2 * pad, 50);
    y += 50 + 24;
    _scroll.contentSize = CGSizeMake(W, y);
}

- (void)share:(id)sender {
    if (!_img) return;
    UIActivityViewController *a = [[UIActivityViewController alloc] initWithActivityItems:@[_img] applicationActivities:nil];
    if ([sender isKindOfClass:UIBarButtonItem.class]) a.popoverPresentationController.barButtonItem = sender;
    else { a.popoverPresentationController.sourceView = _share; a.popoverPresentationController.sourceRect = _share.bounds; }
    [self presentViewController:a animated:YES completion:nil];
}

@end
