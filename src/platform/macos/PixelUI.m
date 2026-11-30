#import "platform/PixelUI.h"

const CGFloat PIXEL = 2;

NSColor *PixelColor(PixelTone tone) {
  return [NSColor colorWithSRGBRed:((tone >> 16) & 0xFF) / 255.0
                             green:((tone >> 8) & 0xFF) / 255.0
                              blue:(tone & 0xFF) / 255.0
                             alpha:1];
}

NSFont *PixelFont(CGFloat size) {
  NSFont *font = [NSFont fontWithName:@"DepartureMono-Regular" size:size];
  return font
             ?: [NSFont monospacedSystemFontOfSize:size
                                            weight:NSFontWeightBold];
}

NSString *PixelClock(double seconds) {
  int total = (int)ceil(MAX(seconds, 0));
  return [NSString stringWithFormat:@"%02d:%02d", total / 60, total % 60];
}

void PixelFill(NSRect rect, NSColor *color) {
  [color setFill];
  [NSBezierPath fillRect:rect];
}

void PixelFillNotched(NSRect rect, NSColor *color) {
  PixelFill(NSInsetRect(rect, PIXEL, 0), color);
  PixelFill(NSInsetRect(rect, 0, PIXEL), color);
}

void PixelDrawPanel(NSRect box) {
  PixelFillNotched(box, PixelColor(PixelToneInk));
  NSRect inner = NSInsetRect(box, PIXEL, PIXEL);
  PixelFillNotched(inner, PixelColor(PixelTonePanel));
  NSRect topBevel = NSMakeRect(NSMinX(inner) + PIXEL, NSMinY(inner),
                               NSWidth(inner) - 2 * PIXEL, PIXEL);
  NSRect bottomBevel = NSOffsetRect(topBevel, 0, NSHeight(inner) - PIXEL);
  PixelFill(topBevel, PixelColor(PixelTonePanelLight));
  PixelFill(bottomBevel, PixelColor(PixelTonePanelDark));
}

static NSRect TailRow(CGFloat centerX, CGFloat y, int widthInPixels) {
  CGFloat width = widthInPixels * PIXEL;
  CGFloat x = floor((centerX - width / 2) / PIXEL) * PIXEL;
  return NSMakeRect(x, y, width, PIXEL);
}

void PixelDrawTail(NSRect box, CGFloat centerX, BOOL pointsUp) {
  for (int row = 0; row < 4; row++) {
    CGFloat y = pointsUp ? NSMinY(box) - row * PIXEL
                         : NSMaxY(box) - PIXEL + row * PIXEL;
    PixelFill(TailRow(centerX, y, 7 - 2 * row), PixelColor(PixelToneInk));
    if (row < 3) {
      PixelFill(TailRow(centerX, y, 5 - 2 * row), PixelColor(PixelTonePanel));
    }
  }
}

@implementation PixelFlippedView

- (BOOL)isFlipped {
  return YES;
}

@end

@interface PixelButton ()
@property(nonatomic) BOOL hovered;
@property(strong) NSTrackingArea *hoverArea;
@end

@implementation PixelButton

+ (instancetype)buttonWithTitle:(NSString *)title
                          style:(PixelButtonStyle)style
                         target:(id)target
                         action:(SEL)action {
  PixelButton *button = [[self alloc] initWithFrame:NSZeroRect];
  button.title = title;
  button.style = style;
  button.target = target;
  button.action = action;
  button.bordered = NO;
  button.focusRingType = NSFocusRingTypeNone;
  return button;
}

- (BOOL)isFlipped {
  return YES;
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
  return YES;
}

- (void)setActive:(BOOL)active {
  if (_active == active) {
    return;
  }
  _active = active;
  self.needsDisplay = YES;
}

- (void)setEnabled:(BOOL)enabled {
  if (self.enabled == enabled) {
    return;
  }
  [super setEnabled:enabled];
  self.needsDisplay = YES;
}

- (void)updateTrackingAreas {
  [super updateTrackingAreas];
  if (self.hoverArea) {
    [self removeTrackingArea:self.hoverArea];
  }
  NSTrackingAreaOptions options = NSTrackingMouseEnteredAndExited |
                                  NSTrackingActiveAlways |
                                  NSTrackingInVisibleRect;
  self.hoverArea = [[NSTrackingArea alloc] initWithRect:NSZeroRect
                                                options:options
                                                  owner:self
                                               userInfo:nil];
  [self addTrackingArea:self.hoverArea];
}

- (void)mouseEntered:(NSEvent *)event {
  self.hovered = YES;
  self.needsDisplay = YES;
}

- (void)mouseExited:(NSEvent *)event {
  self.hovered = NO;
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  CGContextRef context = NSGraphicsContext.currentContext.CGContext;
  CGContextSaveGState(context);
  if (!self.enabled) {
    CGContextSetAlpha(context, 0.35);
  }
  BOOL pressed = self.isHighlighted;
  if (self.style != PixelButtonStyleGhost) {
    [self drawBodyPressed:pressed];
  }
  [self drawTitlePressed:pressed];
  CGContextRestoreGState(context);
}

- (void)drawBodyPressed:(BOOL)pressed {
  NSColor *fill = [self fillColor];
  PixelFillNotched(self.bounds, PixelColor(PixelToneInk));
  NSRect inner = NSInsetRect(self.bounds, PIXEL, PIXEL);
  PixelFill(inner, fill);
  if (pressed) {
    return;
  }
  NSRect highlight =
      NSMakeRect(NSMinX(inner), NSMinY(inner), NSWidth(inner), PIXEL);
  NSRect shade = NSOffsetRect(highlight, 0, NSHeight(inner) - PIXEL);
  PixelFill(highlight, [fill blendedColorWithFraction:0.3
                                              ofColor:NSColor.whiteColor]);
  PixelFill(shade, [fill blendedColorWithFraction:0.35
                                          ofColor:NSColor.blackColor]);
}

- (NSColor *)fillColor {
  PixelTone tone = PixelTonePanelLight;
  if (self.style == PixelButtonStylePrimary) {
    tone = PixelToneOrange;
  } else if (self.active) {
    tone = PixelToneYellow;
  }
  NSColor *color = PixelColor(tone);
  if (self.hovered && self.enabled) {
    return [color blendedColorWithFraction:0.15 ofColor:NSColor.whiteColor];
  }
  return color;
}

- (NSColor *)titleColor {
  if (self.style == PixelButtonStyleGhost) {
    return PixelColor(self.hovered && self.enabled ? PixelToneCream
                                                   : PixelToneMuted);
  }
  if (self.style == PixelButtonStylePrimary || self.active) {
    return PixelColor(PixelToneInk);
  }
  return PixelColor(PixelToneCream);
}

- (void)drawTitlePressed:(BOOL)pressed {
  NSDictionary *attributes = @{
    NSFontAttributeName : PixelFont(11),
    NSForegroundColorAttributeName : [self titleColor],
  };
  NSSize size = [self.title sizeWithAttributes:attributes];
  CGFloat offset = 0;
  if (self.style != PixelButtonStyleGhost) {
    offset = pressed ? PIXEL / 2 : -PIXEL / 2;
  }
  NSPoint origin =
      NSMakePoint(round(NSMidX(self.bounds) - size.width / 2),
                  round(NSMidY(self.bounds) - size.height / 2 + offset));
  [self.title drawAtPoint:origin withAttributes:attributes];
}

@end

#define PIXEL_COUNT(array) ((int)(sizeof(array) / sizeof((array)[0])))

static const int SPEAKER_PIXELS[][2] = {
    {0, 2}, {0, 3}, {0, 4}, {1, 2}, {1, 3}, {1, 4}, {2, 1}, {2, 2}, {2, 3},
    {2, 4}, {2, 5}, {3, 0}, {3, 1}, {3, 2}, {3, 3}, {3, 4}, {3, 5}, {3, 6},
};
static const int WAVE_PIXELS[][2] = {
    {5, 2}, {5, 3}, {5, 4}, {6, 1}, {7, 2}, {7, 3}, {7, 4}, {6, 5},
};
static const int MUTE_PIXELS[][2] = {
    {5, 2}, {7, 2}, {6, 3}, {5, 4}, {7, 4},
};

static void FillPixels(const int pixels[][2], int count, NSPoint origin,
                       NSColor *color) {
  for (int i = 0; i < count; i++) {
    NSRect pixel = NSMakeRect(origin.x + pixels[i][0] * PIXEL,
                              origin.y + pixels[i][1] * PIXEL, PIXEL, PIXEL);
    PixelFill(pixel, color);
  }
}

@implementation PixelSpeakerButton

- (void)setMuted:(BOOL)muted {
  if (_muted == muted) {
    return;
  }
  _muted = muted;
  self.toolTip = muted ? @"Sound off" : @"Sound on";
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  NSPoint origin = NSMakePoint(round((NSWidth(self.bounds) - 9 * PIXEL) / 2),
                               round((NSHeight(self.bounds) - 7 * PIXEL) / 2));
  NSColor *color = [self iconColor];
  FillPixels(SPEAKER_PIXELS, PIXEL_COUNT(SPEAKER_PIXELS), origin, color);
  if (self.muted) {
    FillPixels(MUTE_PIXELS, PIXEL_COUNT(MUTE_PIXELS), origin, color);
  } else {
    FillPixels(WAVE_PIXELS, PIXEL_COUNT(WAVE_PIXELS), origin, color);
  }
}

- (NSColor *)iconColor {
  if (self.hovered) {
    return PixelColor(PixelToneYellow);
  }
  return PixelColor(self.muted ? PixelToneMuted : PixelToneCream);
}

@end

@implementation PixelProgress

- (BOOL)isFlipped {
  return YES;
}

- (void)setValue:(double)value {
  double clamped = MIN(MAX(value, 0), 1);
  if (fabs(clamped - _value) < 0.001) {
    return;
  }
  _value = clamped;
  self.needsDisplay = YES;
}

- (void)setFillColor:(NSColor *)fillColor {
  if ([_fillColor isEqual:fillColor]) {
    return;
  }
  _fillColor = fillColor;
  self.needsDisplay = YES;
}

- (void)drawRect:(NSRect)dirtyRect {
  PixelFillNotched(self.bounds, PixelColor(PixelToneInk));
  NSRect inner = NSInsetRect(self.bounds, PIXEL, PIXEL);
  PixelFill(inner, PixelColor(PixelTonePanelDark));

  CGFloat step = PIXEL * 4;
  int count = (int)floor((NSWidth(inner) - PIXEL) / step);
  CGFloat used = count * step + PIXEL;
  CGFloat x = NSMinX(inner) + PIXEL +
              floor((NSWidth(inner) - used) / 2 / PIXEL) * PIXEL;
  int filled = (int)round(self.value * count);
  NSColor *fill = self.fillColor ?: PixelColor(PixelToneOrange);
  NSColor *empty = PixelColor(PixelTonePanelLight);

  for (int i = 0; i < count; i++) {
    NSRect segment = NSMakeRect(x + i * step, NSMinY(inner) + PIXEL,
                                step - PIXEL, NSHeight(inner) - 2 * PIXEL);
    PixelFill(segment, i < filled ? fill : empty);
  }
}

@end
