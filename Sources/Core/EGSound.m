#import "EGSound.h"
#import <AVFoundation/AVFoundation.h>
#import <UIKit/UIKit.h>

static const int kVoicesPerEffect = 3;

// iOS 9 apps get a small file-descriptor budget, and every AVAudioPlayer made from a URL keeps
// its file open. With ~400 sounds, preloading a player per file crashed the app at launch.
// So: effect files are read into memory once and their players are made on first use (from
// NSData, which holds no descriptor); voice lines are opened only when spoken.
static NSMutableDictionary<NSString *, NSData *> *gEffectData;
static NSMutableDictionary<NSString *, NSMutableArray<AVAudioPlayer *> *> *gEffects;
static NSMutableDictionary<NSString *, NSURL *> *gVoiceURLs;
static AVAudioPlayer *gCurrentVoice;

@implementation EGSound

+ (void)preload {
	if (gEffectData) return;
	// Playback category so sound works even with the side switch on mute.
	[[AVAudioSession sharedInstance] setCategory:AVAudioSessionCategoryPlayback error:nil];
	[[AVAudioSession sharedInstance] setActive:YES error:nil];
	// A phone call, Siri or another app can deactivate the session; take it back when the
	// interruption ends or the app returns, or later prompts would be silent.
	void (^reactivate)(NSNotification *) = ^(NSNotification *n) {
		[[AVAudioSession sharedInstance] setActive:YES error:nil];
	};
	NSNotificationCenter *nc = [NSNotificationCenter defaultCenter];
	[nc addObserverForName:UIApplicationDidBecomeActiveNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:reactivate];
	[nc addObserverForName:AVAudioSessionInterruptionNotification object:nil queue:[NSOperationQueue mainQueue] usingBlock:^(NSNotification *n) {
		if ([n.userInfo[AVAudioSessionInterruptionTypeKey] unsignedIntegerValue] == AVAudioSessionInterruptionTypeEnded) reactivate(n);
	}];
	gEffectData = [NSMutableDictionary new];
	gEffects = [NSMutableDictionary new];
	gVoiceURLs = [NSMutableDictionary new];
	NSString *dir = [[NSBundle mainBundle].resourcePath stringByAppendingPathComponent:@"Sounds"];
	for (NSString *file in [[NSFileManager defaultManager] contentsOfDirectoryAtPath:dir error:nil]) {
		if (![file.pathExtension isEqualToString:@"wav"]) continue;
		NSString *path = [dir stringByAppendingPathComponent:file];
		NSString *base = file.stringByDeletingPathExtension;
		if ([base hasPrefix:@"sfx_"]) {
			NSData *data = [NSData dataWithContentsOfFile:path];
			if (data) gEffectData[[base substringFromIndex:4]] = data;
		} else if ([base hasPrefix:@"vo_"]) {
			gVoiceURLs[[base substringFromIndex:3]] = [NSURL fileURLWithPath:path];
		}
	}
}

+ (void)play:(NSString *)name {
	[self play:name volume:1.0];
}

+ (void)play:(NSString *)name volume:(float)volume {
	NSData *data = gEffectData[name];
	if (!data) return;
	NSMutableArray<AVAudioPlayer *> *players = gEffects[name];
	if (!players) gEffects[name] = players = [NSMutableArray array];
	// Use an idle copy; make another if all are busy; at the cap, restart the one furthest along.
	AVAudioPlayer *pick = nil;
	for (AVAudioPlayer *p in players) {
		if (!p.playing) { pick = p; break; }
	}
	if (!pick && players.count < kVoicesPerEffect) {
		pick = [[AVAudioPlayer alloc] initWithData:data error:nil];
		if (pick) [players addObject:pick];
	}
	if (!pick) {
		for (AVAudioPlayer *p in players)
			if (!pick || p.currentTime > pick.currentTime) pick = p;
	}
	pick.currentTime = 0;
	pick.volume = volume;
	[pick play];
}

+ (void)say:(NSString *)name {
	NSURL *url = gVoiceURLs[name];
	if (!url) return;
	[gCurrentVoice stop];
	gCurrentVoice = [[AVAudioPlayer alloc] initWithContentsOfURL:url error:nil];
	[gCurrentVoice play];
}

@end
