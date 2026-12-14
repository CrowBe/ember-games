#import "EGDoctorInternal.h"

// Every texture is drawn once, by the portable drawing code in EGDoctorDraw*.h, and cached by EGArt.
// Keys start "dr_" (the voice clips start "doctor_").

#define DRAW(key, w, h, body) \
	[EGArt textureNamed:(key) size:CGSizeMake((w), (h)) draw:^(CGContextRef ctx, CGSize s) { (void)s; DrCtx c = ctx; body; }]

@implementation EGDoctorScene (Art)

+ (SKTexture *)roomTexture {
	return [EGArt backgroundNamed:@"dr_room" size:CGSizeMake(1024, 768) draw:^(CGContextRef ctx, CGSize s) { DrDrawRoom(ctx); }];
}
+ (SKTexture *)bedTexture { return DRAW(@"dr_bed", 580, 190, DrDrawBed(c)); }
+ (SKTexture *)doorwayTexture { return DRAW(@"dr_doorway", 190, 400, DrDrawDoorway(c)); }
+ (SKTexture *)doorLeafTexture { return DRAW(@"dr_leaf", 160, 360, DrDrawDoorLeaf(c)); }
+ (SKTexture *)trayTexture { return DRAW(@"dr_tray", 1024, DR_TRAY_H, DrDrawTray(c)); }
+ (SKTexture *)chartTexture { return DRAW(@"dr_chart", 250, 230, DrDrawChart(c)); }
+ (SKTexture *)badgeTexture:(int)a { return DRAW(([NSString stringWithFormat:@"dr_badge%d", a]), 64, 64, DrDrawBadge(c, a)); }
+ (SKTexture *)headTexture:(int)a { return DRAW(([NSString stringWithFormat:@"dr_head%d", a]), DR_HEAD_W, DR_HEAD_H, DrDrawHead(c, a)); }
+ (SKTexture *)bodyTexture:(int)a { return DRAW(([NSString stringWithFormat:@"dr_body%d", a]), DR_BODY_W, DR_BODY_H, DrDrawBody(c, a)); }
+ (SKTexture *)faceTexture:(int)a mood:(int)m {
	return DRAW(([NSString stringWithFormat:@"dr_face%d_%d", a, m]), DR_FACE_W, DR_FACE_H, DrDrawFace(c, a, m));
}
+ (SKTexture *)skeletonTexture:(int)limb {
	return DRAW(([NSString stringWithFormat:@"dr_skel%d", limb]), DR_SKEL_W, DR_SKEL_H, DrDrawSkeleton(c, limb));
}
+ (SKTexture *)toolTexture:(int)tool variant:(int)v {
	NSString *key = [NSString stringWithFormat:@"dr_tool%d_%d", tool, v];
	switch (tool) {
		case DrSteth: return DRAW(key, DR_ICON, DR_ICON, DrDrawStethoscope(c));
		case DrThermo: return DRAW(key, DR_ICON, DR_ICON, DrDrawThermometer(c));
		case DrPlaster: return DRAW(key, DR_ICON, DR_ICON, DrDrawPlasterBox(c));
		case DrMedicine: return DRAW(key, DR_ICON, DR_ICON, DrDrawMedicine(c));
		case DrCream: return DRAW(key, DR_ICON, DR_ICON, DrDrawCreamTube(c));
		case DrXray: return DRAW(key, DR_ICON, DR_ICON, DrDrawScanner(c));
		case DrTissue: return DRAW(key, DR_ICON, DR_ICON, DrDrawTissueBox(c));
		case DrScope: return DRAW(key, DR_ICON, DR_ICON, DrDrawOtoscope(c));
		case DrCastRoll: return DRAW(key, DR_ICON, DR_ICON, DrDrawCastRoll(c, v));
		case DrTweezers: return DRAW(key, DR_ICON, DR_ICON, DrDrawTweezers(c));
		default: return DRAW(key, 170, 140, DrDrawWarmBottle(c));
	}
}
+ (SKTexture *)dragTexture:(int)tool {
	if (tool == DrPlaster) return [self plasterTexture];
	if (tool == DrTissue) return DRAW(@"dr_tissue", 96, 80, DrDrawTissue(c));
	return nil;
}
+ (SKTexture *)spoonTexture { return DRAW(@"dr_spoon", 100, 60, DrDrawSpoon(c, 1)); }
+ (SKTexture *)plasterTexture { return DRAW(@"dr_plaster", 104, 48, DrDrawPlaster(c)); }
+ (SKTexture *)castTexture:(int)color { return DRAW(([NSString stringWithFormat:@"dr_cast%d", color]), 64, 160, DrDrawCast(c, color)); }
+ (SKTexture *)lensFrameTexture { return DRAW(@"dr_lens", 220, 180, DrDrawLensFrame(c)); }
+ (SKTexture *)spotTexture { return DRAW(@"dr_spot", 44, 44, DrDrawSpot(c)); }
+ (SKTexture *)markTexture { return DRAW(@"dr_mark", 84, 84, DrDrawMark(c)); }
+ (SKTexture *)painTexture { return DRAW(@"dr_pain", 90, 90, DrDrawPain(c)); }
+ (SKTexture *)dropletTexture { return DRAW(@"dr_drop", 28, 38, DrDrawDroplet(c)); }
+ (SKTexture *)puffTexture { return DRAW(@"dr_puff", 64, 56, DrDrawPuff(c)); }
+ (SKTexture *)ringTexture { return DRAW(@"dr_ring", 200, 200, DrDrawRing(c)); }
+ (SKTexture *)ladybirdTexture { return DRAW(@"dr_lady", 64, 56, DrDrawLadybird(c)); }
+ (SKTexture *)dotTexture:(BOOL)filled { return DRAW(([NSString stringWithFormat:@"dr_dot%d", filled]), 30, 30, DrDrawDot(c, filled)); }
+ (SKTexture *)numeralTexture:(int)n { return DRAW(([NSString stringWithFormat:@"dr_num%d", n]), 64, 64, DrDrawNumeral(c, n)); }
+ (SKTexture *)earViewTexture { return DRAW(@"dr_earview", 220, 220, DrDrawEarView(c)); }
+ (SKTexture *)mouthViewTexture { return DRAW(@"dr_mouthview", 220, 220, DrDrawMouthView(c)); }
+ (SKTexture *)doorGlowTexture { return DRAW(@"dr_doorglow", 240, 450, DrDrawDoorGlow(c)); }
+ (SKTexture *)pawTexture { return DRAW(@"dr_paw", 64, 64, DrDrawPaw(c)); }
+ (SKTexture *)handTexture { return DRAW(@"dr_hand", 100, 136, DrDrawHand(c)); }
+ (SKTexture *)gaugeTexture {
	return [EGArt textureNamed:@"dr_gauge" size:CGSizeMake(34, 130) draw:^(CGContextRef ctx, CGSize s) {
		DrCtx c = ctx;
		DrBegin(c, 34, 130, 0, 0);
		DrRRectO(c, -13, -58, 26, 116, 13, 0xFFFFFF, 0x7C93A6, 3);
		for (int i = 0; i < 5; i++) DrLineW(c, 5, -40 + i * 20, 12, -40 + i * 20, 2, 0x7C93A6, 1);
	}];
}

// The Doctor tile on the Play menu: a teddy peeking up from the bottom, a teal clinic badge and a stethoscope.
+ (SKTexture *)tileTextureOfSize:(CGSize)size {
	return [EGArt textureNamed:@"tile_doctor" size:size draw:^(CGContextRef ctx, CGSize s) {
		DrCtx c = ctx;
		DrBegin(c, s.width, s.height, 0, 0);
		float w = s.width, h = s.height;
		DrRRectPath(c, -w / 2 + 6, -h / 2 + 6, w - 12, h - 12, 36);
		DrSave(c);
		DrClipPath(c);
		DrRRectPath(c, -w / 2, -h / 2, w, h, 0);
		DrGradLinear(c, 0, h / 2, 0, -h / 2, 0xBEEBF5, 1, 0x78C3E1, 1);
		DrOval(c, -w / 2 + 70, h / 2 - 60, 90, 90, 0xFFFFFF, 0.25f);
		gDrNested = 1;
		DrSave(c);
		DrTranslate(c, 70, -h / 2 - 90);
		DrScale(c, 1.0f, 1.0f);
		DrDrawBody(c, DrTeddy);
		DrDrawHead(c, DrTeddy);
		DrDrawFace(c, DrTeddy, DrMoodHappy);
		DrRestore(c);
		DrSave(c);
		DrTranslate(c, -w / 2 + 112, -20);
		DrScale(c, 1.5f, 1.5f);
		DrDrawStethoscope(c);
		DrRestore(c);
		gDrNested = 0;
		DrOvalO(c, -w / 2 + 96, -h / 2 + 62, 40, 40, 0xFFFFFF, 0x087E83, 5);
		DrRRect(c, -w / 2 + 74, -h / 2 + 55, 44, 14, 3, 0x087E83, 1);
		DrRRect(c, -w / 2 + 89, -h / 2 + 40, 14, 44, 3, 0x087E83, 1);
		DrRestore(c);
		DrRRectPath(c, -w / 2 + 6, -h / 2 + 6, w - 12, h - 12, 36);
		DrStrokeHex(c, 0xFFFFFF, 1);
		DrStrokePath(c, 8);
	}];
}

@end
