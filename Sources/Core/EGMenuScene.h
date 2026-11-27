#import "EGScene.h"

@interface EGMenuScene : EGScene
// The games shown on the home menu, in order. Each class is an EGScene subclass adopting EGGame.
+ (NSArray<Class> *)games;
@end
