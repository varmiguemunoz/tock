#import "platform/PetWindow.h"

@implementation PetWindow

- (instancetype)initFloating {
  NSSize size = [PetView preferredSize];
  NSRect frame = NSMakeRect(0, 0, size.width, size.height);
  self = [super initWithContentRect:frame
                          styleMask:NSWindowStyleMaskBorderless
                            backing:NSBackingStoreBuffered
                              defer:NO];
  if (!self) {
    return nil;
  }
  self.level = NSFloatingWindowLevel;
  self.collectionBehavior = NSWindowCollectionBehaviorCanJoinAllSpaces |
                            NSWindowCollectionBehaviorStationary |
                            NSWindowCollectionBehaviorFullScreenAuxiliary |
                            NSWindowCollectionBehaviorIgnoresCycle;
  self.backgroundColor = NSColor.clearColor;
  self.opaque = NO;
  self.hasShadow = NO;
  self.petView = [[PetView alloc] initWithFrame:frame];
  self.contentView = self.petView;
  return self;
}

- (BOOL)canBecomeKeyWindow {
  return NO;
}

- (NSRect)spriteRectOnScreen {
  NSRect sprite = [PetView spriteRect];
  return NSOffsetRect(sprite, NSMinX(self.frame), NSMinY(self.frame));
}

@end
