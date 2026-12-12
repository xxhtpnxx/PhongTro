#import <UIKit/UIKit.h>

// Small toolkit that draws every screen as bordered, ruled tables (bảng kẻ ô).

typedef NS_ENUM(NSInteger, PTRowStyle) {
    PTRowNormal, PTRowHeader, PTRowTotal, PTRowAccent, PTRowDebt, PTRowButton,
};

// One cell (column) of a row. Chainable: [[[PTCol t:@"P101"] w:66] b]
@interface PTCol : NSObject
@property (nonatomic, copy) NSString *text, *sub, *caption;
@property (nonatomic) CGFloat width, size;          // width 0 = flexible
@property (nonatomic) NSTextAlignment align;
@property (nonatomic, strong) UIColor *color, *dotColor, *pillColor;
@property (nonatomic) CGFloat pillRadius;           // -1 = capsule
@property (nonatomic) BOOL bold;
+ (instancetype)t:(NSString *)text;
- (instancetype)w:(CGFloat)width;
- (instancetype)right;
- (instancetype)center;
- (instancetype)b;
- (instancetype)c:(UIColor *)color;
- (instancetype)s:(NSString *)sub;
- (instancetype)cap:(NSString *)caption;
- (instancetype)dot:(UIColor *)color;
- (instancetype)sz:(CGFloat)size;
- (instancetype)pill:(UIColor *)color;   // rounded status label (Đã đóng / Nợ …)
- (instancetype)tag:(UIColor *)color;    // rounded-rect badge (room number)
@end

@interface PTRow : NSObject
@property (nonatomic, copy) NSArray<PTCol *> *cols;
@property (nonatomic) PTRowStyle style;
@property (nonatomic) CGFloat height;
@property (nonatomic, copy) void (^tap)(UIView *src);
@property (nonatomic, copy) void (^del)(void);
@property (nonatomic, strong) UIView *control;
@property (nonatomic) BOOL boxed;
+ (instancetype)cols:(NSArray<PTCol *> *)cols;
+ (instancetype)header:(NSArray<PTCol *> *)cols;
+ (instancetype)button:(NSString *)title color:(UIColor *)color tap:(void (^)(UIView *src))tap;
+ (instancetype)field:(NSString *)label value:(NSString *)value tap:(void (^)(UIView *src))tap;
+ (instancetype)note:(NSString *)text;
+ (instancetype)control:(UIView *)view height:(CGFloat)height boxed:(BOOL)boxed;
- (instancetype)as:(PTRowStyle)style;
- (instancetype)h:(CGFloat)height;
- (instancetype)onTap:(void (^)(UIView *src))tap;
- (instancetype)onDelete:(void (^)(void))del;
@end

@interface PTSection : NSObject
@property (nonatomic, copy) NSString *title, *footer;
@property (nonatomic, copy) NSArray<PTRow *> *rows;
+ (instancetype)title:(NSString *)title rows:(NSArray<PTRow *> *)rows;
- (instancetype)foot:(NSString *)footer;
@end

// Base screen: subclasses return sections from -buildSections; -reload redraws.
@interface PTTableVC : UITableViewController
@property (nonatomic, copy) NSArray<PTSection *> *sections;
- (NSArray<PTSection *> *)buildSections;
- (void)reload;
@end
