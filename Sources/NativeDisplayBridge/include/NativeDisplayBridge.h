#import <Foundation/Foundation.h>
#import <CoreGraphics/CoreGraphics.h>

NS_ASSUME_NONNULL_BEGIN
/// Runtime-checked access to MonitorPanel's native whole-display underscan.
@interface MFNativeDisplayControl : NSObject
@property(nonatomic, readonly) CGDirectDisplayID displayID;
@property(nonatomic, readonly) double minimumScale;
@property(nonatomic, readonly) double maximumScale;
@property(nonatomic, readonly) double originalScale;
@property(nonatomic, readonly) double currentScale;
- (nullable instancetype)initWithDisplayID:(CGDirectDisplayID)displayID error:(NSError **)error;
- (BOOL)setScale:(double)scale error:(NSError **)error;
- (BOOL)restoreWithError:(NSError **)error;
@end
NS_ASSUME_NONNULL_END
