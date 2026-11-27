#import <Foundation/Foundation.h>

// Preloaded sound playback. Effects ("sfx_<name>.wav") can overlap;
// voice lines ("vo_<name>.wav") share one channel so prompts never babble.
@interface EGSound : NSObject
+ (void)preload;
+ (void)play:(NSString *)name;
+ (void)play:(NSString *)name volume:(float)volume;
+ (void)say:(NSString *)name;
@end
