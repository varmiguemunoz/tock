#import <Cocoa/Cocoa.h>

extern const CGFloat PIXEL;

typedef NS_ENUM(uint32_t, PixelTone) {
  PixelToneInk = 0x0A070A,
  PixelTonePanel = 0x1E1A26,
  PixelTonePanelLight = 0x3A3346,
  PixelTonePanelDark = 0x110E16,
  PixelToneOrange = 0xFD8548,
  PixelToneYellow = 0xF8B915,
  PixelToneLilac = 0x8E80A5,
  PixelToneCream = 0xFAF6EB,
  PixelToneMuted = 0x6E6480,
};

typedef NS_ENUM(NSInteger, PixelButtonStyle) {
  PixelButtonStylePrimary,
  PixelButtonStyleChip,
  PixelButtonStyleGhost,
};

NSColor *PixelColor(PixelTone tone);
NSFont *PixelFont(CGFloat size);
NSString *PixelClock(double seconds);
void PixelFill(NSRect rect, NSColor *color);
void PixelFillNotched(NSRect rect, NSColor *color);
void PixelDrawPanel(NSRect box);
void PixelDrawTail(NSRect box, CGFloat centerX, BOOL pointsUp);

@interface PixelFlippedView : NSView
@end

@interface PixelButton : NSButton
@property(nonatomic) PixelButtonStyle style;
@property(nonatomic) BOOL active;
+ (instancetype)buttonWithTitle:(NSString *)title
                          style:(PixelButtonStyle)style
                         target:(id)target
                         action:(SEL)action;
@end

@interface PixelSpeakerButton : PixelButton
@property(nonatomic) BOOL muted;
@end

@interface PixelProgress : NSView
@property(nonatomic) double value;
@property(strong, nonatomic) NSColor *fillColor;
@end
