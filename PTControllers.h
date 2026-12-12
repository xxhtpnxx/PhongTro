#import <UIKit/UIKit.h>
#import "PTGrid.h"
#import "PTStore.h"
#import "PTUtil.h"

@interface HousesVC : PTTableVC
@end

@interface HouseVC : PTTableVC
- (instancetype)initWithHouse:(NSMutableDictionary *)house;
@end

@interface RoomVC : PTTableVC
- (instancetype)initWithHouse:(NSMutableDictionary *)house room:(NSMutableDictionary *)room;
@end

@interface BillVC : PTTableVC
- (instancetype)initWithHouse:(NSMutableDictionary *)house room:(NSMutableDictionary *)room bill:(NSMutableDictionary *)bill;
@end

@interface ServicesVC : PTTableVC
- (instancetype)initWithHouse:(NSMutableDictionary *)house;
@end

@interface ServiceEditVC : PTTableVC
- (instancetype)initWithHouse:(NSMutableDictionary *)house service:(NSMutableDictionary *)service;  // nil = new
@end

@interface DebtVC : PTTableVC
@end

@interface SettingsVC : PTTableVC
@end
