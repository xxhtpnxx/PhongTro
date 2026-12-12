#import "PTControllers.h"

// Services & prices of one house
@implementation ServicesVC {
    NSMutableDictionary *_h;
}

- (instancetype)initWithHouse:(NSMutableDictionary *)house {
    if ((self = [super init])) _h = house;
    return self;
}

- (void)viewDidLoad {
    [super viewDidLoad];
    self.title = @"Dịch vụ";
    self.navigationItem.rightBarButtonItem = [[UIBarButtonItem alloc] initWithBarButtonSystemItem:UIBarButtonSystemItemAdd
                                                                                           target:self action:@selector(addService)];
}

- (NSArray<PTSection *> *)buildSections {
    __weak typeof(self) ws = self;
    NSMutableDictionary *house = _h;
    NSMutableArray *rows = [NSMutableArray arrayWithObject:[PTRow header:@[
        [PTCol t:@"Dịch vụ"], [[PTCol t:@"Cách tính"] w:104], [[[PTCol t:@"Đơn giá"] w:104] right]]]];

    for (NSMutableDictionary *sv in _h[@"services"]) {
        NSInteger k = [sv[@"kind"] integerValue];
        NSString *sub = [sv[@"auto"] boolValue] ? @"Tự thêm cho phòng mới" : nil;
        PTRow *r = [[PTRow cols:@[
            [[[PTCol t:sv[@"name"]] b] s:sub],
            [[[PTCol t:@[@"Chỉ số", @"Cố định", @"Số lượng"][MIN(MAX(k, 0), 2)]] w:104] pill:PTKindColor(k)],
            [[[[[PTCol t:PTNumber([sv[@"price"] doubleValue])] w:104] right] b] s:[@"/" stringByAppendingString:sv[@"unit"] ?: @""]],
        ]] h:58];
        [r onTap:^(UIView *src) {
            [ws.navigationController pushViewController:[[ServiceEditVC alloc] initWithHouse:house service:sv] animated:YES];
        }];
        [r onDelete:^{ [ws confirmDelete:sv]; }];
        [rows addObject:r];
    }
    if (rows.count == 1) [rows addObject:[PTRow note:@"Chưa có dịch vụ. Bấm + để thêm."]];

    return @[
        [[PTSection title:[NSString stringWithFormat:@"Áp dụng cho %@", _h[@"name"]] rows:rows]
         foot:@"Theo chỉ số: lấy số mới trừ số cũ (điện, nước).\nCố định: mỗi phòng một khoản hằng tháng (thang máy, rác, wifi…).\nTheo số lượng: nhân với số người, số xe… của từng phòng."],
        [PTSection title:nil rows:@[[PTRow button:@"+ Thêm dịch vụ" color:PTTint() tap:^(UIView *src) { [ws addService]; }]]],
    ];
}

- (void)addService {
    [self.navigationController pushViewController:[[ServiceEditVC alloc] initWithHouse:_h service:nil] animated:YES];
}

- (void)confirmDelete:(NSMutableDictionary *)sv {
    NSString *msg = [NSString stringWithFormat:@"Xoá dịch vụ %@? Các phòng sẽ không còn tính khoản này. Hoá đơn cũ giữ nguyên.", sv[@"name"]];
    PTSheet(self, msg, self.view, @[@[@"Xoá dịch vụ", @(UIAlertActionStyleDestructive), ^{
        [PTStore.shared removeService:sv fromHouse:self->_h];
        [self reload];
    }]]);
}

@end
