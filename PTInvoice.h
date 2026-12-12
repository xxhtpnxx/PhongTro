#import <UIKit/UIKit.h>

// Bank account (stored in NSUserDefaults) used for the VietQR code on invoices
NSArray<NSArray<NSString *> *> *PTBanks(void);   // @[ @[name, BIN] ]
NSString *PTBankName(void);
NSString *PTBankBin(void);
NSString *PTBankAccount(void);
NSString *PTBankOwner(void);
NSInteger PTDueDay(void);                        // day of the next month the bill is due
BOOL PTBankReady(void);

NSString *PTAscii(NSString *s);                  // "Trần Thị" -> "Tran Thi"
NSString *PTDueDate(NSString *month);            // "12/2026" -> "05/01/2027"
NSString *PTTransferNote(NSDictionary *bill, NSDictionary *room);
NSString *PTVietQR(double amount, NSString *note);
UIImage *PTQRImage(NSString *payload, CGFloat side);
UIImage *PTInvoiceImage(NSDictionary *bill, NSDictionary *room, NSDictionary *house);
