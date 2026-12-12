#import <Foundation/Foundation.h>

typedef NS_ENUM(NSInteger, PTKind) {
    PTKindMeter = 0,   // reading new - old  (điện, nước)
    PTKindFixed = 1,   // fixed per room per month (thang máy, rác, wifi…)
    PTKindQty   = 2,   // price x quantity (người, xe…)
};

// house:   id, name, address, services[], rooms[]
// service: id, name, kind, price, unit, auto, defQty
// room:    id, name, price, deposit, tenantName, tenantPhone, tenantStart,
//          use{serviceId: qty}, meter{serviceId: reading}, bills[]
// bill:    id, month, lines[{name, qty, note, price, amount}], total, paid, paidMonth
@interface PTStore : NSObject
@property (nonatomic, strong) NSMutableArray<NSMutableDictionary *> *houses;

+ (instancetype)shared;
- (void)save;
- (void)resetSample;
- (NSString *)exportJSON;
- (BOOL)importJSON:(NSString *)json;

// Houses / rooms / services
- (NSMutableDictionary *)newHouse:(NSString *)name address:(NSString *)address;
- (NSMutableDictionary *)addRoomTo:(NSMutableDictionary *)house name:(NSString *)name price:(double)price;
- (NSMutableDictionary *)newService:(NSString *)name kind:(NSInteger)kind price:(double)price
                               unit:(NSString *)unit autoAdd:(BOOL)autoAdd defQty:(double)defQty;
- (NSInteger)applyService:(NSDictionary *)service toAllRoomsOf:(NSMutableDictionary *)house;
- (void)removeService:(NSDictionary *)service fromHouse:(NSMutableDictionary *)house;
- (void)setUse:(NSDictionary *)service room:(NSMutableDictionary *)room on:(BOOL)on;
- (double)useOf:(NSDictionary *)service room:(NSDictionary *)room;
- (double)meterOf:(NSDictionary *)service room:(NSDictionary *)room;

// Bills
- (NSMutableDictionary *)makeBillForRoom:(NSMutableDictionary *)room house:(NSDictionary *)house
                                readings:(NSDictionary<NSString *, NSNumber *> *)readings other:(double)other;
- (void)setBill:(NSMutableDictionary *)bill paid:(BOOL)paid;
- (double)previewTotalForRoom:(NSDictionary *)room house:(NSDictionary *)house readings:(NSDictionary *)readings;
- (BOOL)hasBillThisMonth:(NSDictionary *)room;
- (NSString *)billText:(NSDictionary *)bill room:(NSDictionary *)room house:(NSDictionary *)house;

// Totals
- (BOOL)isRented:(NSDictionary *)room;
- (NSInteger)rentedCount:(NSDictionary *)house;
- (double)rentOfHouse:(NSDictionary *)house;
- (double)debtOfRoom:(NSDictionary *)room;
- (double)debtOfHouse:(NSDictionary *)house;
- (double)collectedThisMonth;
- (double)collectedInMonth:(NSString *)month;
- (void)billTotalsForMonth:(NSString *)month paid:(double *)paid unpaid:(double *)unpaid;
- (NSArray<NSDictionary *> *)unpaidBills;   // @{ @"house", @"room", @"bill" }
@end
