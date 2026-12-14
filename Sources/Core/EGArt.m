#import "EGArt.h"

static NSMutableDictionary<NSString *, SKTexture *> *gCache;
static CGFloat gRenderScale; // 0: screen scale

@implementation EGArt

+ (void)setRenderScale:(CGFloat)scale {
	gRenderScale = scale;
}

+ (UIImage *)imageOfSize:(CGSize)size opaque:(BOOL)opaque draw:(EGDrawBlock)draw {
#if __IPHONE_OS_VERSION_MIN_REQUIRED >= 120000
	// App Store build (iOS 15+): UIGraphicsBeginImageContext is deprecated. Standard range keeps
	// textures at 8 bits per channel (the preferred format may be 16-bit on wide-colour screens).
	UIGraphicsImageRendererFormat *fmt = [UIGraphicsImageRendererFormat preferredFormat];
	fmt.opaque = opaque;
	fmt.preferredRange = UIGraphicsImageRendererFormatRangeStandard;
	if (gRenderScale > 0) fmt.scale = gRenderScale;
	UIGraphicsImageRenderer *r = [[UIGraphicsImageRenderer alloc] initWithSize:size format:fmt];
	return [r imageWithActions:^(UIGraphicsImageRendererContext *rc) {
		draw(rc.CGContext, size);
	}];
#else
	// iOS 9 build for the jailbroken iPad mini.
	UIGraphicsBeginImageContextWithOptions(size, opaque, gRenderScale);
	draw(UIGraphicsGetCurrentContext(), size);
	UIImage *img = UIGraphicsGetImageFromCurrentImageContext();
	UIGraphicsEndImageContext();
	return img;
#endif
}

+ (SKTexture *)render:(NSString *)key size:(CGSize)size opaque:(BOOL)opaque draw:(EGDrawBlock)draw {
	if (!gCache) gCache = [NSMutableDictionary new];
	SKTexture *tex = gCache[key];
	if (tex) return tex;
	tex = [SKTexture textureWithImage:[self imageOfSize:size opaque:opaque draw:draw]];
	gCache[key] = tex;
	return tex;
}

+ (SKTexture *)textureNamed:(NSString *)key size:(CGSize)size draw:(EGDrawBlock)draw {
	return [self render:key size:size opaque:NO draw:draw];
}

+ (SKTexture *)backgroundNamed:(NSString *)key size:(CGSize)size draw:(EGDrawBlock)draw {
	return [self render:key size:size opaque:YES draw:draw];
}

+ (void)purge {
	[gCache removeAllObjects];
}

#pragma mark - Helpers

+ (void)fillVerticalGradient:(CGContextRef)ctx rect:(CGRect)r top:(UIColor *)top bottom:(UIColor *)bottom {
	CGColorSpaceRef cs = CGColorSpaceCreateDeviceRGB();
	NSArray *colors = @[ (__bridge id)top.CGColor, (__bridge id)bottom.CGColor ];
	CGGradientRef g = CGGradientCreateWithColors(cs, (__bridge CFArrayRef)colors, NULL);
	CGContextSaveGState(ctx);
	CGContextClipToRect(ctx, r);
	CGContextDrawLinearGradient(ctx, g, CGPointMake(0, CGRectGetMinY(r)), CGPointMake(0, CGRectGetMaxY(r)), 0);
	CGContextRestoreGState(ctx);
	CGGradientRelease(g);
	CGColorSpaceRelease(cs);
}

+ (UIBezierPath *)starPathCenter:(CGPoint)c outer:(CGFloat)ro inner:(CGFloat)ri points:(int)n {
	UIBezierPath *p = [UIBezierPath bezierPath];
	for (int i = 0; i < n * 2; i++) {
		CGFloat a = M_PI / n * i - M_PI_2;
		CGFloat r = (i % 2 == 0) ? ro : ri;
		CGPoint pt = CGPointMake(c.x + r * cos(a), c.y + r * sin(a));
		if (i == 0) [p moveToPoint:pt]; else [p addLineToPoint:pt];
	}
	[p closePath];
	return p;
}

+ (void)drawSnowflake:(CGContextRef)ctx center:(CGPoint)c radius:(CGFloat)r width:(CGFloat)w color:(UIColor *)color {
	[color setStroke];
	[color setFill];
	UIBezierPath *p = [UIBezierPath bezierPath];
	p.lineWidth = w;
	p.lineCapStyle = kCGLineCapRound;
	for (int k = 0; k < 6; k++) {
		CGFloat a = M_PI / 3 * k - M_PI_2;
		CGPoint end = CGPointMake(c.x + r * cos(a), c.y + r * sin(a));
		[p moveToPoint:c];
		[p addLineToPoint:end];
		CGFloat fracs[2] = {0.5, 0.75};
		CGFloat lens[2] = {0.3, 0.2};
		for (int j = 0; j < 2; j++) {
			CGPoint b = CGPointMake(c.x + r * fracs[j] * cos(a), c.y + r * fracs[j] * sin(a));
			for (int s = -1; s <= 1; s += 2) {
				CGFloat ba = a + s * M_PI / 4;
				[p moveToPoint:b];
				[p addLineToPoint:CGPointMake(b.x + r * lens[j] * cos(ba), b.y + r * lens[j] * sin(ba))];
			}
		}
	}
	[p stroke];
	[[UIBezierPath bezierPathWithOvalInRect:CGRectMake(c.x - w * 1.3, c.y - w * 1.3, w * 2.6, w * 2.6)] fill];
}

+ (void)drawCastle:(CGContextRef)ctx base:(CGPoint)p scale:(CGFloat)s color:(UIColor *)color {
	// Generic fairy-tale castle silhouette; p is bottom-center.
	[color setFill];
	CGFloat x = p.x, y = p.y;
	UIRectFill(CGRectMake(x - 90 * s, y - 110 * s, 180 * s, 110 * s));       // main wall
	UIRectFill(CGRectMake(x - 30 * s, y - 190 * s, 60 * s, 90 * s));         // keep
	CGFloat towers[4][3] = {{-110, 30, 160}, {80, 30, 160}, {-55, 26, 140}, {29, 26, 140}};
	for (int i = 0; i < 4; i++) {
		CGFloat tx = x + towers[i][0] * s, tw = towers[i][1] * s, th = towers[i][2] * s;
		UIRectFill(CGRectMake(tx, y - th, tw, th));
		UIBezierPath *roof = [UIBezierPath bezierPath];
		[roof moveToPoint:CGPointMake(tx - 6 * s, y - th)];
		[roof addLineToPoint:CGPointMake(tx + tw / 2, y - th - 60 * s)];
		[roof addLineToPoint:CGPointMake(tx + tw + 6 * s, y - th)];
		[roof fill];
	}
	UIBezierPath *spire = [UIBezierPath bezierPath];
	[spire moveToPoint:CGPointMake(x - 36 * s, y - 190 * s)];
	[spire addLineToPoint:CGPointMake(x, y - 280 * s)];
	[spire addLineToPoint:CGPointMake(x + 36 * s, y - 190 * s)];
	[spire fill];
}

+ (void)fillEllipse:(CGRect)r color:(UIColor *)c {
	[c setFill];
	[[UIBezierPath bezierPathWithOvalInRect:r] fill];
}

+ (void)drawEyesAt:(CGPoint)c spacing:(CGFloat)sp radius:(CGFloat)r {
	for (int s = -1; s <= 1; s += 2) {
		CGPoint e = CGPointMake(c.x + s * sp / 2, c.y);
		[self fillEllipse:CGRectMake(e.x - r, e.y - r * 1.15, r * 2, r * 2.3) color:EGRGB(40, 30, 40)];
		[self fillEllipse:CGRectMake(e.x - r * 0.15, e.y - r * 0.85, r * 0.7, r * 0.7) color:[UIColor whiteColor]];
	}
}

+ (void)drawSmileAt:(CGPoint)c width:(CGFloat)w {
	UIBezierPath *p = [UIBezierPath bezierPath];
	[p moveToPoint:CGPointMake(c.x - w / 2, c.y)];
	[p addQuadCurveToPoint:CGPointMake(c.x + w / 2, c.y) controlPoint:CGPointMake(c.x, c.y + w * 0.55)];
	p.lineWidth = MAX(3, w * 0.12);
	p.lineCapStyle = kCGLineCapRound;
	[EGRGB(40, 30, 40) setStroke];
	[p stroke];
}

#pragma mark - Shared textures

+ (SKTexture *)sparkle {
	return [self textureNamed:@"sparkle" size:CGSizeMake(48, 48) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor whiteColor] setFill];
		[[self starPathCenter:CGPointMake(24, 24) outer:23 inner:6 points:4] fill];
	}];
}

+ (SKTexture *)dot {
	return [self textureNamed:@"dot" size:CGSizeMake(32, 32) draw:^(CGContextRef ctx, CGSize s) {
		[self fillEllipse:CGRectMake(2, 2, 28, 28) color:[UIColor whiteColor]];
	}];
}

+ (SKTexture *)star {
	return [self textureNamed:@"star" size:CGSizeMake(64, 64) draw:^(CGContextRef ctx, CGSize s) {
		[[UIColor whiteColor] setFill];
		[[self starPathCenter:CGPointMake(32, 33) outer:30 inner:13 points:5] fill];
	}];
}

+ (SKTexture *)heart {
	return [self textureNamed:@"heart" size:CGSizeMake(64, 60) draw:^(CGContextRef ctx, CGSize s) {
		UIBezierPath *p = [UIBezierPath bezierPath];
		[p moveToPoint:CGPointMake(32, 56)];
		[p addCurveToPoint:CGPointMake(4, 20) controlPoint1:CGPointMake(20, 46) controlPoint2:CGPointMake(4, 36)];
		[p addArcWithCenter:CGPointMake(18, 18) radius:14 startAngle:M_PI endAngle:0 clockwise:YES];
		[p addArcWithCenter:CGPointMake(46, 18) radius:14 startAngle:M_PI endAngle:0 clockwise:YES];
		[p addCurveToPoint:CGPointMake(32, 56) controlPoint1:CGPointMake(60, 36) controlPoint2:CGPointMake(44, 46)];
		[[UIColor whiteColor] setFill];
		[p fill];
	}];
}

+ (SKTexture *)snowflake {
	return [self textureNamed:@"snowflake" size:CGSizeMake(128, 128) draw:^(CGContextRef ctx, CGSize s) {
		// Soft glow disc behind the flake so it reads on any sky.
		[self fillEllipse:CGRectMake(14, 14, 100, 100) color:[UIColor colorWithRed:0.75 green:0.88 blue:1 alpha:0.35]];
		[self drawSnowflake:ctx center:CGPointMake(64, 64) radius:54 width:9 color:[UIColor whiteColor]];
	}];
}

+ (SKTexture *)homeButton {
	return [self textureNamed:@"home" size:CGSizeMake(124, 124) draw:^(CGContextRef ctx, CGSize s) {
		[self fillEllipse:CGRectMake(4, 8, 116, 116) color:[UIColor colorWithWhite:0 alpha:0.18]];
		[self fillEllipse:CGRectMake(4, 2, 116, 116) color:EGRGB(255, 200, 60)];
		[self fillEllipse:CGRectMake(12, 10, 100, 100) color:EGRGB(255, 225, 110)];
		// House.
		UIBezierPath *roof = [UIBezierPath bezierPath];
		[roof moveToPoint:CGPointMake(30, 60)];
		[roof addLineToPoint:CGPointMake(62, 30)];
		[roof addLineToPoint:CGPointMake(94, 60)];
		[roof closePath];
		[EGRGB(225, 70, 80) setFill];
		[roof fill];
		[EGRGB(255, 255, 255) setFill];
		UIRectFill(CGRectMake(38, 58, 48, 34));
		[EGRGB(120, 80, 200) setFill];
		[[UIBezierPath bezierPathWithRoundedRect:CGRectMake(55, 70, 15, 22) cornerRadius:5] fill];
	}];
}

@end
