#import "platform/PetView.h"

#import <ImageIO/ImageIO.h>
#import <QuartzCore/QuartzCore.h>

#import "platform/PixelUI.h"

static const CGFloat BADGE_WIDTH = 52;
static const CGFloat BADGE_HEIGHT = 18;
static const CGFloat BADGE_GAP = 2;
static const CGFloat DRAG_THRESHOLD = 3;

static NSDictionary *NoImplicitAnimations(void) {
  NSNull *none = NSNull.null;
  return @{
    @"contents" : none,
    @"hidden" : none,
    @"string" : none,
    @"foregroundColor" : none,
    @"bounds" : none,
    @"position" : none,
  };
}

@interface PetView ()
@property(strong) NSArray *frames;
@property(strong) CALayer *spriteLayer;
@property(strong) CALayer *badgeLayer;
@property(strong) CATextLayer *badgeText;
@property(nonatomic) NSPoint dragStartMouse;
@property(nonatomic) NSPoint dragStartOrigin;
@property(nonatomic) BOOL dragging;
@end

@implementation PetView

+ (NSSize)preferredSize {
  NSRect sprite = [self spriteRect];
  return NSMakeSize(NSWidth(sprite), NSMaxY(sprite));
}

+ (NSRect)spriteRect {
  return NSMakeRect(0, BADGE_HEIGHT + BADGE_GAP, PET_FRAME_W * PET_SCALE,
                    PET_FRAME_H * PET_SCALE);
}

- (instancetype)initWithFrame:(NSRect)frame {
  self = [super initWithFrame:frame];
  if (!self) {
    return nil;
  }
  CALayer *root = [CALayer layer];
  root.actions = NoImplicitAnimations();
  self.layer = root;
  self.wantsLayer = YES;
  [root addSublayer:[self makeSpriteLayer]];
  [root addSublayer:[self makeBadgeLayer]];
  return self;
}

- (CALayer *)makeSpriteLayer {
  self.spriteLayer = [CALayer layer];
  self.spriteLayer.frame = [PetView spriteRect];
  self.spriteLayer.contentsGravity = kCAGravityResize;
  self.spriteLayer.magnificationFilter = kCAFilterNearest;
  self.spriteLayer.minificationFilter = kCAFilterNearest;
  self.spriteLayer.actions = NoImplicitAnimations();
  return self.spriteLayer;
}

- (CALayer *)makeBadgeLayer {
  CGFloat x = round((NSWidth([PetView spriteRect]) - BADGE_WIDTH) / 2);
  self.badgeLayer = [CALayer layer];
  self.badgeLayer.frame = CGRectMake(x, 0, BADGE_WIDTH, BADGE_HEIGHT);
  self.badgeLayer.backgroundColor = PixelColor(PixelTonePanel).CGColor;
  self.badgeLayer.borderColor = PixelColor(PixelToneInk).CGColor;
  self.badgeLayer.borderWidth = PIXEL;
  self.badgeLayer.hidden = YES;
  self.badgeLayer.actions = NoImplicitAnimations();

  self.badgeText = [CATextLayer layer];
  self.badgeText.frame = CGRectMake(0, 1, BADGE_WIDTH, BADGE_HEIGHT - 4);
  self.badgeText.font = (__bridge CFTypeRef)PixelFont(11);
  self.badgeText.fontSize = 11;
  self.badgeText.alignmentMode = kCAAlignmentCenter;
  self.badgeText.contentsScale = 2;
  self.badgeText.actions = NoImplicitAnimations();
  [self.badgeLayer addSublayer:self.badgeText];
  return self.badgeLayer;
}

- (void)viewDidChangeBackingProperties {
  [super viewDidChangeBackingProperties];
  self.badgeText.contentsScale = self.window.backingScaleFactor ?: 2;
}

- (BOOL)loadSheetAtPath:(NSString *)path sheet:(const SpriteSheet *)sheet {
  NSURL *url = [NSURL fileURLWithPath:path];
  CGImageSourceRef source =
      CGImageSourceCreateWithURL((__bridge CFURLRef)url, NULL);
  if (!source) {
    return NO;
  }
  CGImageRef image = CGImageSourceCreateImageAtIndex(source, 0, NULL);
  CFRelease(source);
  if (!image) {
    return NO;
  }
  NSMutableArray *frames =
      [NSMutableArray arrayWithCapacity:sheet->total_frames];
  for (int i = 0; i < sheet->total_frames; i++) {
    int x, y;
    sprite_frame_origin(sheet, i, &x, &y);
    CGRect rect = CGRectMake(x, y, sheet->frame_width, sheet->frame_height);
    CGImageRef frame = CGImageCreateWithImageInRect(image, rect);
    if (frame) {
      [frames addObject:(__bridge_transfer id)frame];
    }
  }
  CGImageRelease(image);
  self.frames = frames;
  return frames.count == (NSUInteger)sheet->total_frames;
}

- (void)showFrame:(int)index {
  if (index < 0 || index >= (int)self.frames.count) {
    return;
  }
  self.spriteLayer.contents = self.frames[index];
}

- (void)showBadge:(NSString *)text color:(NSColor *)color {
  self.badgeLayer.hidden = (text == nil);
  if (!text) {
    return;
  }
  if (![self.badgeText.string isEqual:text]) {
    self.badgeText.string = text;
  }
  CGColorRef cgColor = color.CGColor;
  if (!CGColorEqualToColor(self.badgeText.foregroundColor, cgColor)) {
    self.badgeText.foregroundColor = cgColor;
  }
}

- (BOOL)acceptsFirstMouse:(NSEvent *)event {
  return YES;
}

- (void)mouseDown:(NSEvent *)event {
  self.dragStartMouse = NSEvent.mouseLocation;
  self.dragStartOrigin = self.window.frame.origin;
  self.dragging = NO;
}

- (void)mouseDragged:(NSEvent *)event {
  NSPoint mouse = NSEvent.mouseLocation;
  CGFloat dx = mouse.x - self.dragStartMouse.x;
  CGFloat dy = mouse.y - self.dragStartMouse.y;
  if (!self.dragging && hypot(dx, dy) < DRAG_THRESHOLD) {
    return;
  }
  if (!self.dragging) {
    self.dragging = YES;
    [self notifyDragChanged:YES];
  }
  NSPoint origin = NSMakePoint(round(self.dragStartOrigin.x + dx),
                               round(self.dragStartOrigin.y + dy));
  [self.window setFrameOrigin:origin];
}

- (void)mouseUp:(NSEvent *)event {
  if (self.dragging) {
    self.dragging = NO;
    [self notifyDragChanged:NO];
    return;
  }
  if (self.onClick) {
    self.onClick();
  }
}

- (void)rightMouseUp:(NSEvent *)event {
  if (self.onClick) {
    self.onClick();
  }
}

- (void)notifyDragChanged:(BOOL)dragging {
  if (self.onDragChanged) {
    self.onDragChanged(dragging);
  }
}

@end
