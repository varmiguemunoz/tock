#import <Cocoa/Cocoa.h>

#include "render/sprite.h"

@interface PetView : NSView

@property(copy) void (^onClick)(void);
@property(copy) void (^onDragChanged)(BOOL dragging);

+ (NSSize)preferredSize;
+ (NSRect)spriteRect;
- (BOOL)loadSheetAtPath:(NSString *)path sheet:(const SpriteSheet *)sheet;
- (void)showFrame:(int)index;
- (void)showBadge:(NSString *)text color:(NSColor *)color;

@end
