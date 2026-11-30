#import <Cocoa/Cocoa.h>

#import "PetView.h"

@interface PetWindow : NSWindow
@property(strong) PetView *petView;
- (instancetype)initFloating;
- (NSRect)spriteRectOnScreen;
@end
