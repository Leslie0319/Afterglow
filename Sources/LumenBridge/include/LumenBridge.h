#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN
/// All calls are serialized by the caller. This interface has no persistent writes.
@interface LMLight : NSObject
+ (nullable instancetype)connect;
- (nullable NSNumber *)mode;
- (nullable NSNumber *)factor;
- (nullable NSNumber *)lidClosed;
- (nullable NSNumber *)logicalState;
- (BOOL)fadeUp:(BOOL)up seconds:(double)seconds NS_SWIFT_NAME(fade(up:seconds:));
@end
NS_ASSUME_NONNULL_END
