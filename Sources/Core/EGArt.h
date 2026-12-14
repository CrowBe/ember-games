#import <SpriteKit/SpriteKit.h>
#import <UIKit/UIKit.h>

typedef void (^EGDrawBlock)(CGContextRef ctx, CGSize size);

// Colors shared across games.
#define EGRGB(r, g, b) [UIColor colorWithRed:(r) / 255.0 green:(g) / 255.0 blue:(b) / 255.0 alpha:1]

// All art is drawn once with Core Graphics and cached as SKTextures by key.
@interface EGArt : NSObject
+ (SKTexture *)textureNamed:(NSString *)key size:(CGSize)size draw:(EGDrawBlock)draw;
// Opaque full-screen texture (faster to blend; use for backgrounds).
+ (SKTexture *)backgroundNamed:(NSString *)key size:(CGSize)size draw:(EGDrawBlock)draw;
+ (void)purge;
// Draw an uncached image (for callers with their own cache).
+ (UIImage *)imageOfSize:(CGSize)size opaque:(BOOL)opaque draw:(EGDrawBlock)draw;
// Pixels per point for drawn art; 0 (the default) uses the screen's scale. Raise it where the
// 1024x768 scene is shown larger than 1:1 (e.g. a 13" iPad) so art stays sharp. Set before
// the first scene is built.
+ (void)setRenderScale:(CGFloat)scale;

// Shared shapes.
+ (SKTexture *)sparkle;                    // white four-point star, tint with colorBlendFactor
+ (SKTexture *)dot;                        // soft white circle
+ (SKTexture *)star;                       // white five-point star
+ (SKTexture *)heart;
+ (SKTexture *)snowflake;
+ (SKTexture *)homeButton;

// Drawing helpers usable inside draw blocks.
+ (void)fillVerticalGradient:(CGContextRef)ctx rect:(CGRect)r top:(UIColor *)top bottom:(UIColor *)bottom;
+ (UIBezierPath *)starPathCenter:(CGPoint)c outer:(CGFloat)ro inner:(CGFloat)ri points:(int)n;
+ (void)drawSnowflake:(CGContextRef)ctx center:(CGPoint)c radius:(CGFloat)r width:(CGFloat)w color:(UIColor *)color;
+ (void)drawCastle:(CGContextRef)ctx base:(CGPoint)p scale:(CGFloat)s color:(UIColor *)color;
+ (void)fillEllipse:(CGRect)r color:(UIColor *)c;
+ (void)drawEyesAt:(CGPoint)c spacing:(CGFloat)sp radius:(CGFloat)r;
+ (void)drawSmileAt:(CGPoint)c width:(CGFloat)w;
@end
