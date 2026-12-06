#import <Foundation/Foundation.h>

NS_ASSUME_NONNULL_BEGIN

/// Runs `block` and returns the Objective-C exception it raised, or nil. Swift cannot catch
/// these; CloudKit raises one when a share setting may not be changed.
NSException * _Nullable NNCatchException(NS_NOESCAPE void (^block)(void));

NS_ASSUME_NONNULL_END
