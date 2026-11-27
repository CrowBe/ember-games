#import "EGArt.h"

// Art and data for Ember's Letters (EGAnimalScene). Everything is drawn once with Core Graphics
// and cached through EGArt.

typedef NS_ENUM(int, EGAnimal) {
	EGCat, EGDog, EGCow, EGPig, EGDuck, EGOwl, EGBear, EGElephant, EGFrog, EGHorse,
	EGMouse, EGPenguin, EGSheep, EGSeal, EGWhale, EGRabbit, EGAnimalCount
};

// Suffix of the animal's voice lines and of sfx_animals_<name>.
const char *EGAnimalName(EGAnimal a);
// Uppercase first letter.
char EGAnimalLetter(EGAnimal a);
// YES when the name starts with the letter's usual sound (owl does not), so it can be used
// for first-sound questions.
BOOL EGAnimalClearStart(EGAnimal a);

static const CGSize EGAnimalSize = {170, 200};

@interface EGLetterArt : NSObject
+ (SKTexture *)animal:(EGAnimal)a;
// Letter in dark ink, centered on its ink. lower = lowercase form.
+ (SKTexture *)glyph:(char)c lower:(BOOL)lower;
+ (SKTexture *)tree;
+ (SKTexture *)bush;
+ (SKTexture *)sign;
+ (SKTexture *)glow;        // soft yellow halo, 240x240
+ (SKTexture *)balloon;     // white, tint with color
+ (SKTexture *)cookie;
+ (SKTexture *)mitten;      // white, tint with color
+ (SKTexture *)clothesline;
+ (SKTexture *)sled;
+ (SKTexture *)seat;        // empty seat on the sled
+ (SKTexture *)iceBlock;
+ (SKTexture *)stump;
+ (SKTexture *)meadow;      // opaque backgrounds
+ (SKTexture *)snowfield;
+ (SKTexture *)menuTileOfSize:(CGSize)size;
@end
