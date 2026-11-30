#ifndef ANIM_H
#define ANIM_H

#include "core/state.h"

typedef enum {
  VISUAL_IDLE,
  VISUAL_WORKING,
  VISUAL_PAUSED,
  VISUAL_CELEBRATE,
  VISUAL_RESTING,
  VISUAL_SLEEPING,
  VISUAL_READY,
  VISUAL_DRAG,
  VISUAL_COUNT
} PetVisual;

typedef struct {
  const int *frames;
  int count;
  int loop_from;
  double fps;
} AnimClip;

typedef struct {
  const AnimClip *clip;
  int index;
  double next_at;
} AnimState;

PetVisual anim_visual_for(const PetCore *core, int dragging,
                          double idle_seconds);
void anim_play(AnimState *anim, PetVisual visual, double now);
int anim_tick(AnimState *anim, double now);
int anim_frame(const AnimState *anim);
double anim_fps(const AnimState *anim);

#endif
