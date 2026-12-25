#import "LumenBridge.h"
#import <dlfcn.h>
#import <objc/runtime.h>

// See Docs/Hardware.md for the private protocol and its limitations.
// Declare only the four messages used here. ARC knows the +1 copy methods.
@protocol ClientMethods
- (id)copyPropertyForKey:(NSString *)name;
- (id)copyKeyboardBacklightIDs;
- (BOOL)setProperty:(id)value forKey:(NSString *)key;
- (BOOL)setProperty:(id)value withKey:(NSString *)key keyboardID:(uint64_t)identifier;
@end

static BOOL expectedABI(Class cls, SEL selector, const char *types) {
    Method m = class_getInstanceMethod(cls, selector);
    if (!m || method_getNumberOfArguments(m) + 1 != strlen(types)) return NO;
    char buffer[32];
    method_getReturnType(m, buffer, sizeof(buffer));
    if (buffer[0] != types[0]) return NO;
    for (unsigned int i = 0; i < method_getNumberOfArguments(m); ++i) {
        method_getArgumentType(m, i, buffer, sizeof(buffer));
        if (buffer[0] != types[i+1]) return NO;
    }
    return YES;
}

@implementation LMLight {
    id<ClientMethods> _client;
    NSArray<NSNumber *> *_keyboardIDs;
}

+ (instancetype)connect {
    static void *library;
    static dispatch_once_t once;
    dispatch_once(&once, ^{
        library = dlopen("/System/Library/PrivateFrameworks/CoreBrightness.framework/CoreBrightness",
                         RTLD_LOCAL | RTLD_LAZY);
    });
    if (!library) return nil;
    Class light = NSClassFromString(@"BrightnessSystemClient");
    Class keyboard = NSClassFromString(@"KeyboardBrightnessClient");
    if (!light || !keyboard ||
        !expectedABI(light, @selector(copyPropertyForKey:), "@@:@") ||
        !expectedABI(light, @selector(setProperty:forKey:), "B@:@@") ||
        !expectedABI(light, @selector(setProperty:withKey:keyboardID:), "B@:@@Q") ||
        !expectedABI(keyboard, @selector(copyKeyboardBacklightIDs), "@@:")) return nil;
    @try {
        id<ClientMethods> kb = [keyboard new];
        NSArray *ids = [kb copyKeyboardBacklightIDs];
        if (![ids isKindOfClass:[NSArray class]] || !ids.count) return nil;
        for (id n in ids) if (![n isKindOfClass:[NSNumber class]]) return nil;
        LMLight *bridge = [self new];
        bridge->_client = [light new];
        bridge->_keyboardIDs = [ids copy];
        return bridge;
    } @catch (NSException *exception) {
        return nil;
    }
}

- (NSNumber *)numberForKey:(NSString *)key field:(NSString *)field {
    @try {
        id result = [_client copyPropertyForKey:key];
        if (field) {
            if (![result isKindOfClass:[NSDictionary class]]) return nil;
            result = result[field];
        }
        return [result isKindOfClass:[NSNumber class]] ? result : nil;
    } @catch (NSException *exception) {
        return nil;
    }
}

- (NSNumber *)mode { return [self numberForKey:@"LEBacklightMode" field:nil]; }
- (NSNumber *)factor { return [self numberForKey:@"LEPWMState" field:@"Factor"]; }
- (NSNumber *)lidClosed { return [self numberForKey:@"CBClamshellState" field:nil]; }
- (NSNumber *)logicalState { return [self numberForKey:@"DisplayLogicalState" field:nil]; }

- (BOOL)fadeUp:(BOOL)up seconds:(double)seconds {
    if (!isfinite(seconds) || seconds < 0.06 || seconds > 120) return NO;
    BOOL ok = NO;
    @try {
        @try {
            if ([_client setProperty:@(seconds) forKey:@"LEPWMFactorFadeDuration"]) {
                ok = [_client setProperty:(up ? @2 : @1) forKey:@"DisplayLogicalState"];
                if (!up) {
                    // Blank also reaches the keyboard. Keep only the keyboards awake.
                    for (NSNumber *identifier in _keyboardIDs) {
                        BOOL sent = [_client setProperty:@2 withKey:@"DisplayLogicalState"
                                             keyboardID:identifier.unsignedLongLongValue];
                        ok = sent && ok;
                    }
                }
            }
        } @finally {
            // The in-flight animation retains its duration. Never leave a long
            // duration in place for the next system-initiated transition.
            BOOL reset = [_client setProperty:@0.0 forKey:@"LEPWMFactorFadeDuration"];
            ok = reset && ok;
        }
    } @catch (NSException *exception) {
        return NO;
    }
    return ok;
}
@end
