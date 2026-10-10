#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN
/// Runtime-only wrapper around macOS's undocumented CGVirtualDisplay family.
@interface MFVirtualDisplay : NSObject
@property(nonatomic, readonly) CGDirectDisplayID displayID;
+ (nullable instancetype)createWithWidth:(NSUInteger)width
                                height:(NSUInteger)height
                                 error:(NSError * _Nullable * _Nullable)error;
@end
NS_ASSUME_NONNULL_END
