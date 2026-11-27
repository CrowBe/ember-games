#import "EGShopScene.h"

@implementation EGShopScene

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_shop" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(255, 232, 170) bottom:EGRGB(255, 190, 120)];
		// Striped awning over a counter with an apple.
		CGFloat w = (s.width - 12) / 8;
		for (int i = 0; i < 8; i++) {
			[(i % 2 ? EGRGB(255, 250, 240) : EGRGB(228, 50, 60)) setFill];
			[[UIBezierPath bezierPathWithRect:CGRectMake(6 + i * w, 6, w + 1, 80)] fill];
			[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(6 + i * w, 60, w + 1, 52)] fill];
		}
		[EGRGB(150, 90, 55) setFill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(0, s.height - 80, s.width, 80)] fill];
		[EGArt fillEllipse:CGRectMake(s.width / 2 - 45, s.height - 150, 90, 80) color:EGRGB(225, 45, 50)];
		[EGArt fillEllipse:CGRectMake(s.width / 2 + 2, s.height - 168, 30, 18) color:EGRGB(80, 170, 70)];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

+ (NSString *)menuVoice { return @"menu_shop"; }

- (void)buildScene {
	[self setBackground:[EGArt backgroundNamed:@"shop_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(255, 238, 190) bottom:EGRGB(255, 205, 140)];
	}]];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p { return NO; }

@end
