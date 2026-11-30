#import "platform/PopupMenu.h"

#import "platform/PixelUI.h"

static const CGFloat PANEL_WIDTH = 176;
static const CGFloat BODY_HEIGHT = 206;
static const CGFloat TAIL_HEIGHT = 8;
static const CGFloat PADDING = 14;
static const CGFloat TAIL_MARGIN = 20;
static const unsigned short ESCAPE_KEY = 53;
static NSString *const MinutesKey = @"sessionMinutes";

@interface DialogView : PixelFlippedView
@property(nonatomic) CGFloat tailX;
@property(nonatomic) BOOL tailOnTop;
@end

@implementation DialogView

- (void)drawRect:(NSRect)dirtyRect {
  CGFloat top = self.tailOnTop ? TAIL_HEIGHT : 0;
  NSRect box = NSMakeRect(0, top, NSWidth(self.bounds), BODY_HEIGHT);
  PixelDrawPanel(box);
  PixelDrawTail(box, self.tailX, self.tailOnTop);
}

@end

@interface PopupMenu ()
@property(strong) DialogView *dialog;
@property(strong) PixelFlippedView *body;
@property(strong) NSTextField *statusLabel;
@property(strong) NSTextField *timeLabel;
@property(strong) PixelProgress *progress;
@property(strong) NSArray<PixelButton *> *durationButtons;
@property(strong) PixelButton *primaryButton;
@property(strong) PixelButton *resetButton;
@property(strong) PixelButton *quitButton;
@property(strong) PixelSpeakerButton *soundButton;
@property(nonatomic) int selectedMinutes;
@end

@implementation PopupMenu

- (instancetype)init {
  NSRect frame = NSMakeRect(0, 0, PANEL_WIDTH, BODY_HEIGHT + TAIL_HEIGHT);
  NSWindowStyleMask style =
      NSWindowStyleMaskBorderless | NSWindowStyleMaskNonactivatingPanel;
  self = [super initWithContentRect:frame
                          styleMask:style
                            backing:NSBackingStoreBuffered
                              defer:YES];
  if (!self) {
    return nil;
  }
  self.level = NSFloatingWindowLevel + 1;
  self.opaque = NO;
  self.backgroundColor = NSColor.clearColor;
  self.hasShadow = YES;
  self.hidesOnDeactivate = NO;
  self.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                            NSWindowCollectionBehaviorFullScreenAuxiliary |
                            NSWindowCollectionBehaviorIgnoresCycle;
  self.selectedMinutes = [self savedMinutes];
  self.dialog = [[DialogView alloc] initWithFrame:frame];
  self.contentView = self.dialog;
  [self buildBody];
  return self;
}

- (BOOL)canBecomeKeyWindow {
  return YES;
}

- (void)keyDown:(NSEvent *)event {
  if (event.keyCode == ESCAPE_KEY) {
    [self hide];
    return;
  }
  [super keyDown:event];
}

- (int)savedMinutes {
  NSInteger minutes =
      [NSUserDefaults.standardUserDefaults integerForKey:MinutesKey];
  return minutes > 0 ? (int)minutes : 5;
}

- (void)buildBody {
  self.body = [[PixelFlippedView alloc]
      initWithFrame:NSMakeRect(0, 0, PANEL_WIDTH, BODY_HEIGHT)];
  [self.dialog addSubview:self.body];

  CGFloat width = PANEL_WIDTH - PADDING * 2;
  CGFloat y = PADDING;
  self.statusLabel = [self addLabelWithSize:11
                                      frame:NSMakeRect(PADDING, y, width, 16)];
  y += 18;
  self.timeLabel = [self addLabelWithSize:33
                                    frame:NSMakeRect(PADDING, y, width, 40)];
  y += 44;
  self.progress =
      [[PixelProgress alloc] initWithFrame:NSMakeRect(PADDING, y, width, 14)];
  [self.body addSubview:self.progress];
  y += 24;
  self.durationButtons = [self addDurationButtonsAtY:y width:width];
  y += 34;
  self.primaryButton = [self addButton:@"START"
                                 style:PixelButtonStylePrimary
                                action:@selector(primaryClicked:)
                                 frame:NSMakeRect(PADDING, y, width, 30)];
  self.primaryButton.keyEquivalent = @"\r";
  y += 40;
  CGFloat half = (width - 8) / 2;
  self.resetButton = [self addButton:@"RESET"
                               style:PixelButtonStyleGhost
                              action:@selector(resetClicked:)
                               frame:NSMakeRect(PADDING, y, half, 20)];
  self.quitButton =
      [self addButton:@"QUIT"
                style:PixelButtonStyleGhost
               action:@selector(quitClicked:)
                frame:NSMakeRect(PADDING + half + 8, y, half, 20)];
  [self addSoundButton];
}

- (void)addSoundButton {
  self.soundButton =
      [PixelSpeakerButton buttonWithTitle:@""
                                    style:PixelButtonStyleGhost
                                   target:self
                                   action:@selector(soundClicked:)];
  self.soundButton.frame =
      NSMakeRect(PANEL_WIDTH - PADDING - 22, PADDING - 2, 22, 20);
  self.soundButton.toolTip = @"Sound on";
  [self.body addSubview:self.soundButton];
}

- (void)showSoundEnabled:(BOOL)enabled {
  self.soundButton.muted = !enabled;
}

- (NSTextField *)addLabelWithSize:(CGFloat)size frame:(NSRect)frame {
  NSTextField *label = [NSTextField labelWithString:@""];
  label.frame = frame;
  label.font = PixelFont(size);
  label.alignment = NSTextAlignmentCenter;
  label.textColor = PixelColor(PixelToneCream);
  [self.body addSubview:label];
  return label;
}

- (PixelButton *)addButton:(NSString *)title
                     style:(PixelButtonStyle)style
                    action:(SEL)action
                     frame:(NSRect)frame {
  PixelButton *button = [PixelButton buttonWithTitle:title
                                               style:style
                                              target:self
                                              action:action];
  button.frame = frame;
  [self.body addSubview:button];
  return button;
}

- (NSArray<PixelButton *> *)addDurationButtonsAtY:(CGFloat)y
                                            width:(CGFloat)width {
  NSArray<NSNumber *> *options = @[ @5, @10, @30 ];
  CGFloat gap = 8;
  CGFloat buttonWidth = (width - gap * (options.count - 1)) / options.count;
  NSMutableArray *buttons = [NSMutableArray array];
  for (NSUInteger i = 0; i < options.count; i++) {
    NSString *title = [NSString stringWithFormat:@"%@M", options[i]];
    NSRect frame =
        NSMakeRect(PADDING + i * (buttonWidth + gap), y, buttonWidth, 26);
    PixelButton *button = [self addButton:title
                                    style:PixelButtonStyleChip
                                   action:@selector(durationClicked:)
                                    frame:frame];
    button.tag = options[i].integerValue;
    [buttons addObject:button];
  }
  return buttons;
}

- (void)showAnchoredTo:(NSRect)anchor {
  NSRect visible = [self screenFor:anchor].visibleFrame;
  CGFloat height = BODY_HEIGHT + TAIL_HEIGHT;
  BOOL above = NSMaxY(anchor) + height <= NSMaxY(visible);
  CGFloat y = above ? NSMaxY(anchor) : NSMinY(anchor) - height;
  CGFloat x = NSMidX(anchor) - PANEL_WIDTH / 2;
  x = MIN(MAX(x, NSMinX(visible)), NSMaxX(visible) - PANEL_WIDTH);

  self.dialog.tailOnTop = !above;
  self.dialog.tailX =
      MIN(MAX(NSMidX(anchor) - x, TAIL_MARGIN), PANEL_WIDTH - TAIL_MARGIN);
  self.dialog.needsDisplay = YES;
  [self.body setFrameOrigin:NSMakePoint(0, above ? 0 : TAIL_HEIGHT)];
  [self setFrame:NSMakeRect(round(x), round(y), PANEL_WIDTH, height)
         display:YES];
  [self makeKeyAndOrderFront:nil];
}

- (NSScreen *)screenFor:(NSRect)rect {
  for (NSScreen *screen in NSScreen.screens) {
    if (NSIntersectsRect(screen.frame, rect)) {
      return screen;
    }
  }
  return NSScreen.mainScreen;
}

- (void)hide {
  [self orderOut:nil];
}

- (void)render:(const PetCore *)core {
  BOOL canStart = pet_can_start(core);
  double seconds = canStart ? self.selectedMinutes * 60 : pet_remaining(core);
  [self setText:PixelClock(seconds) on:self.timeLabel];
  [self setText:[self statusFor:core] on:self.statusLabel];
  self.statusLabel.textColor = [self accentFor:core];

  self.progress.value =
      core->state == STATE_CELEBRATE ? 1 : (canStart ? 0 : pet_progress(core));
  self.progress.fillColor = PixelColor(
      core->state == STATE_RESTING ? PixelToneLilac : PixelToneOrange);

  for (PixelButton *button in self.durationButtons) {
    button.enabled = canStart;
    button.active = button.tag == self.selectedMinutes;
  }
  [self setTitle:[self primaryTitleFor:core] on:self.primaryButton];
  self.primaryButton.enabled = canStart || core->state == STATE_WORKING;
  self.resetButton.enabled = pet_can_cancel(core);
}

- (void)setText:(NSString *)text on:(NSTextField *)label {
  if (![label.stringValue isEqualToString:text]) {
    label.stringValue = text;
  }
}

- (void)setTitle:(NSString *)title on:(NSButton *)button {
  if (![button.title isEqualToString:title]) {
    button.title = title;
  }
}

- (NSString *)statusFor:(const PetCore *)core {
  switch (core->state) {
  case STATE_WORKING:
    return core->is_paused ? @"PAUSED" : @"FOCUSING";
  case STATE_CELEBRATE:
    return @"DONE!";
  case STATE_RESTING:
    return @"BREAK TIME";
  case STATE_READY:
    return @"READY AGAIN!";
  default:
    return @"NEW SESSION";
  }
}

- (NSColor *)accentFor:(const PetCore *)core {
  switch (core->state) {
  case STATE_WORKING:
    return PixelColor(core->is_paused ? PixelToneYellow : PixelToneOrange);
  case STATE_CELEBRATE:
  case STATE_READY:
    return PixelColor(PixelToneYellow);
  default:
    return PixelColor(PixelToneLilac);
  }
}

- (NSString *)primaryTitleFor:(const PetCore *)core {
  switch (core->state) {
  case STATE_WORKING:
    return core->is_paused ? @"RESUME" : @"PAUSE";
  case STATE_CELEBRATE:
    return @"NICE!";
  case STATE_RESTING:
    return @"RESTING...";
  default:
    return @"START";
  }
}

- (void)durationClicked:(PixelButton *)sender {
  self.selectedMinutes = (int)sender.tag;
  [NSUserDefaults.standardUserDefaults setInteger:self.selectedMinutes
                                           forKey:MinutesKey];
  for (PixelButton *button in self.durationButtons) {
    button.active = button == sender;
  }
  [self setText:PixelClock(self.selectedMinutes * 60) on:self.timeLabel];
}

- (void)primaryClicked:(id)sender {
  if (self.onPrimary) {
    self.onPrimary(self.selectedMinutes);
  }
}

- (void)resetClicked:(id)sender {
  if (self.onReset) {
    self.onReset();
  }
}

- (void)quitClicked:(id)sender {
  if (self.onQuit) {
    self.onQuit();
  }
}

- (void)soundClicked:(id)sender {
  if (self.onToggleSound) {
    self.onToggleSound();
  }
}

@end
