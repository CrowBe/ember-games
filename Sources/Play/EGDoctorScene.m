#import "EGDoctorScene.h"

@implementation EGDoctorScene

+ (SKTexture *)menuTileOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_doctor" size:size draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *card = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(6, 6, s.width - 12, s.height - 12) cornerRadius:36];
		CGContextSaveGState(ctx);
		[card addClip];
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(190, 235, 245) bottom:EGRGB(120, 195, 225)];
		// A doctor bag with a white cross.
		UIBezierPath *handle = [UIBezierPath bezierPathWithRoundedRect:CGRectMake(s.width / 2 - 55, 50, 110, 90) cornerRadius:40];
		handle.lineWidth = 16;
		[EGRGB(110, 60, 45) setStroke];
		[handle stroke];
		[EGRGB(222, 50, 60) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(s.width / 2 - 130, 100, 260, 140) cornerRadius:32] fill];
		[[UIColor whiteColor] setFill];
		CGPoint c = CGPointMake(s.width / 2, 170);
		[[UIBezierPath bezierPathWithRect:CGRectMake(c.x - 48, c.y - 16, 96, 32)] fill];
		[[UIBezierPath bezierPathWithRect:CGRectMake(c.x - 16, c.y - 48, 32, 96)] fill];
		CGContextRestoreGState(ctx);
		[[UIColor whiteColor] setStroke];
		card.lineWidth = 8;
		[card stroke];
	}];
}

+ (NSString *)menuVoice { return @"menu_doctor"; }

- (void)buildScene {
	[self setBackground:[EGArt backgroundNamed:@"doctor_bg" size:self.size draw:^(CGContextRef ctx, CGSize s) {
		[EGArt fillVerticalGradient:ctx rect:CGRectMake(0, 0, s.width, s.height) top:EGRGB(205, 240, 248) bottom:EGRGB(150, 210, 230)];
	}]];
}

- (BOOL)touchBegan:(UITouch *)touch at:(CGPoint)p { return NO; }

@end
