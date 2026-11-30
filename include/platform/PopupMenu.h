#import <Cocoa/Cocoa.h>

#include "core/state.h"

@interface PopupMenu : NSPanel

@property(copy) void (^onPrimary)(int minutes);
@property(copy) void (^onReset)(void);
@property(copy) void (^onQuit)(void);

- (instancetype)init;
- (void)showAnchoredTo:(NSRect)anchor;
- (void)hide;
- (void)render:(const PetCore *)core;

@end
