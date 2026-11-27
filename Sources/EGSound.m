#import "EGSound.h"
#import <AVFoundation/AVFoundation.h>

static const int kVoicesPerEffect = 3;

static NSMutableDictionary<NSString *, NSArray<AVAudioPlayer *> *> *gEffects;
static NSMutableDictionary<NSString *, AVAudioPlayer *> *gVoices;
static AVAudioPlayer *gCurrentVoice;

@implementation EGSound

+ (AVAudioPlayer *)playerFor:(NSURL *)url {
	AVAudioPlayer *p = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:nil];
	[p prepareToPlay];
	return p;
}

+ (void)preload {
	if (gEffects) return;
	// Playback category so sound works even with the side switch on mute.
	[[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
	[[AVAudioSession sharedInstance] setActive:YES error:nil];
	gEffects = [NSMutableDictionary new];
	gVoices = [NSMutableDictionary new];
	NSString *dir = [[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"];
	for (NSString *file in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil]) {
		if (![file.pathExtension isEqualToString:@"wav"]) continue;
		NSURL *url = [NSURL fileURLWithPath:[dir stringByAppendingPathComponent:file]];
		NSString *base = file.stringByDeletingPathExtension;
		if ([base hasPrefix:@"sfx_"]) {
			NSMutableArray *players = [NSMutableArray array];
			for (int i = 0; i < kVoicesPerEffect; i++) {
				AVAudioPlayer *p = [self playerFor:url];
				if (p) [players addObject:p];
			}
			gEffects[[base substringFromIndex:4]] = players;
		} else if ([base hasPrefix:@"vo_"]) {
			AVAudioPlayer *p = [self playerFor:url];
			if (p) gVoices[[base substringFromIndex:3]] = p;
		}
	}
}

+ (void)play:(NSString *)name {
	[self play:name volume:1.0];
}

+ (void)play:(NSString *)name volume:(float)volume {
	NSArray<AVAudioPlayer *> *players = gEffects[name];
	if (!players.count) return;
	// Use an idle copy; if all are busy, restart the one furthest along.
	AVAudioPlayer *pick = nil;
	for (AVAudioPlayer *p in players) {
		if (!p.playing) { pick = p; break; }
		if (!pick || p.currentTime > pick.currentTime) pick = p;
	}
	pick.currentTime = 0;
	pick.volume = volume;
	[pick play];
}

+ (void)say:(NSString *)name {
	AVAudioPlayer *p = gVoices[name];
	if (!p) return;
	if (gCurrentVoice.playing) [gCurrentVoice stop];
	p.currentTime = 0;
	[p play];
	gCurrentVoice = p;
}

@end
