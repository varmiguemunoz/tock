#import "platform/AppDelegate.h"

#import "platform/PetWindow.h"
#import "platform/PixelUI.h"
#import "platform/PopupMenu.h"

#include "core/state.h"
#include "core/timer.h"
#include "render/anim.h"
#include "render/sprite.h"

static NSString *const PositionXKey = @"petX";
static NSString *const PositionYKey = @"petY";
static NSString *const SoundEnabledKey = @"soundEnabled";
static const CGFloat SCREEN_MARGIN = 40;
static const float SOUND_VOLUME = 0.35;

@interface AppDelegate ()
@property(strong) PetWindow *petWindow;
@property(strong) PopupMenu *popup;
@property(strong) NSTimer *timer;
@property(strong) id outsideClickMonitor;
@property(nonatomic) PetVisual visual;
@property(nonatomic) BOOL dragging;
@property(nonatomic) double lastInteraction;
@property(strong) NSSound *startSound;
@property(strong) NSSound *finishSound;
@property(strong) NSSound *pauseSound;
@property(strong) NSSound *resumeSound;
@end

@implementation AppDelegate {
  PetCore _core;
  AnimState _anim;
  SpriteSheet _sheet;
}

- (void)applicationDidFinishLaunching:(NSNotification *)notification {
  pet_init(&_core);
  sprite_init(&_sheet, PET_FRAME_W, PET_FRAME_H, PET_COLUMNS, PET_ROWS);
  self.visual = VISUAL_COUNT;
  [self touch];
  [self setUpSounds];
  [self setUpPetWindow];
  [self setUpPopup];
  [self watchOutsideClicks];
  [self refresh];
}

- (void)applicationWillTerminate:(NSNotification *)notification {
  [self savePosition];
}

- (void)setUpPetWindow {
  self.petWindow = [[PetWindow alloc] initFloating];
  NSString *path = [NSBundle.mainBundle pathForResource:@"pet" ofType:@"png"];
  if (!path || ![self.petWindow.petView loadSheetAtPath:path sheet:&_sheet]) {
    NSLog(@"tock: could not load sprite sheet at %@", path);
  }
  __weak typeof(self) weakSelf = self;
  self.petWindow.petView.onClick = ^{
    [weakSelf togglePopup];
  };
  self.petWindow.petView.onDragChanged = ^(BOOL dragging) {
    [weakSelf dragChanged:dragging];
  };
  [self.petWindow setFrameOrigin:[self savedOrigin]];
  [self.petWindow orderFrontRegardless];
}

- (void)setUpPopup {
  self.popup = [[PopupMenu alloc] init];
  __weak typeof(self) weakSelf = self;
  self.popup.onPrimary = ^(int minutes) {
    [weakSelf primaryAction:minutes];
  };
  self.popup.onReset = ^{
    [weakSelf resetAction];
  };
  self.popup.onQuit = ^{
    [NSApp terminate:nil];
  };
  self.popup.onToggleSound = ^{
    [weakSelf toggleSound];
  };
  [self.popup showSoundEnabled:[self soundEnabled]];
}

- (void)setUpSounds {
  [NSUserDefaults.standardUserDefaults registerDefaults:@{SoundEnabledKey : @YES}];
  self.startSound = [self loadSound:@"start"];
  self.finishSound = [self loadSound:@"finish"];
  self.pauseSound = [self loadSound:@"pause"];
  self.resumeSound = [self loadSound:@"resume"];
}

- (NSSound *)loadSound:(NSString *)name {
  NSSound *sound = [NSSound soundNamed:name];
  sound.volume = SOUND_VOLUME;
  return sound;
}

- (BOOL)soundEnabled {
  return [NSUserDefaults.standardUserDefaults boolForKey:SoundEnabledKey];
}

- (void)toggleSound {
  BOOL enabled = ![self soundEnabled];
  [NSUserDefaults.standardUserDefaults setBool:enabled forKey:SoundEnabledKey];
  [self.popup showSoundEnabled:enabled];
  [self touch];
}

- (void)playSound:(NSSound *)sound {
  if (![self soundEnabled]) {
    return;
  }
  [sound stop];
  [sound play];
}

- (void)watchOutsideClicks {
  __weak typeof(self) weakSelf = self;
  NSEventMask mask = NSEventMaskLeftMouseDown | NSEventMaskRightMouseDown;
  self.outsideClickMonitor =
      [NSEvent addGlobalMonitorForEventsMatchingMask:mask
                                             handler:^(NSEvent *event) {
                                               (void)event;
                                               [weakSelf.popup hide];
                                             }];
}

- (void)touch {
  self.lastInteraction = monotonic_now();
}

- (void)togglePopup {
  [self touch];
  if (self.popup.isVisible) {
    [self.popup hide];
    return;
  }
  [self.popup render:&_core];
  [self.popup showAnchoredTo:[self.petWindow spriteRectOnScreen]];
  [self refresh];
}

- (void)dragChanged:(BOOL)dragging {
  self.dragging = dragging;
  [self touch];
  if (dragging) {
    [self.popup hide];
  } else {
    [self savePosition];
  }
  [self refresh];
}

- (void)primaryAction:(int)minutes {
  [self touch];
  if (pet_can_start(&_core)) {
    pet_start_session(&_core, minutes * 60);
    [self playSound:self.startSound];
  } else {
    pet_toggle_pause(&_core);
    [self playSound:_core.is_paused ? self.pauseSound : self.resumeSound];
  }
  [self refresh];
}

- (void)resetAction {
  [self touch];
  pet_cancel_session(&_core);
  [self refresh];
}

- (void)refresh {
  double now = monotonic_now();
  if (pet_tick(&_core) && _core.state == STATE_CELEBRATE) {
    [self playSound:self.finishSound];
  }
  [self syncVisual:now];
  if (anim_tick(&_anim, now)) {
    [self.petWindow.petView showFrame:anim_frame(&_anim)];
  }
  [self.petWindow.petView showBadge:[self badgeText] color:[self badgeColor]];
  if (self.popup.isVisible) {
    [self.popup render:&_core];
  }
}

- (void)syncVisual:(double)now {
  PetVisual next =
      anim_visual_for(&_core, self.dragging, now - self.lastInteraction);
  if (next == self.visual) {
    return;
  }
  self.visual = next;
  anim_play(&_anim, next, now);
  [self.petWindow.petView showFrame:anim_frame(&_anim)];
  [self scheduleTimerAtFps:anim_fps(&_anim)];
}

- (void)scheduleTimerAtFps:(double)fps {
  [self.timer invalidate];
  NSTimeInterval interval = 1.0 / MAX(fps, 1.0);
  self.timer = [NSTimer timerWithTimeInterval:interval
                                       target:self
                                     selector:@selector(timerFired:)
                                     userInfo:nil
                                      repeats:YES];
  self.timer.tolerance = interval * 0.2;
  [NSRunLoop.mainRunLoop addTimer:self.timer forMode:NSRunLoopCommonModes];
}

- (void)timerFired:(NSTimer *)timer {
  [self refresh];
}

- (NSString *)badgeText {
  if (_core.state != STATE_WORKING && _core.state != STATE_RESTING) {
    return nil;
  }
  return PixelClock(pet_remaining(&_core));
}

- (NSColor *)badgeColor {
  if (_core.state == STATE_RESTING) {
    return PixelColor(PixelToneLilac);
  }
  return PixelColor(_core.is_paused ? PixelToneYellow : PixelToneOrange);
}

- (NSPoint)savedOrigin {
  NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
  NSSize size = self.petWindow.frame.size;
  if (![defaults objectForKey:PositionXKey]) {
    NSRect visible = NSScreen.mainScreen.visibleFrame;
    return NSMakePoint(NSMaxX(visible) - size.width - SCREEN_MARGIN,
                       NSMinY(visible) + SCREEN_MARGIN);
  }
  NSPoint saved = NSMakePoint([defaults doubleForKey:PositionXKey],
                              [defaults doubleForKey:PositionYKey]);
  return [self clampOrigin:saved size:size];
}

- (NSPoint)clampOrigin:(NSPoint)origin size:(NSSize)size {
  NSPoint center =
      NSMakePoint(origin.x + size.width / 2, origin.y + size.height / 2);
  NSScreen *target = NSScreen.mainScreen;
  for (NSScreen *screen in NSScreen.screens) {
    if (NSPointInRect(center, screen.frame)) {
      target = screen;
    }
  }
  NSRect visible = target.visibleFrame;
  CGFloat x = MIN(MAX(origin.x, NSMinX(visible)), NSMaxX(visible) - size.width);
  CGFloat y =
      MIN(MAX(origin.y, NSMinY(visible)), NSMaxY(visible) - size.height);
  return NSMakePoint(round(x), round(y));
}

- (void)savePosition {
  NSPoint origin = [self clampOrigin:self.petWindow.frame.origin
                                size:self.petWindow.frame.size];
  [self.petWindow setFrameOrigin:origin];
  NSUserDefaults *defaults = NSUserDefaults.standardUserDefaults;
  [defaults setDouble:origin.x forKey:PositionXKey];
  [defaults setDouble:origin.y forKey:PositionYKey];
}

@end
