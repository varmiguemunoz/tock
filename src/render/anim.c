#include "render/anim.h"

#define LENGTH(array) ((int)(sizeof(array) / sizeof((array)[0])))
#define DROWSY_AFTER_SECONDS 300.0

static const int IDLE_FRAMES[] = {1, 2, 3, 4, 3, 2, 1, 2, 3, 4, 5, 6, 7};
static const int WORKING_FRAMES[] = {16, 17, 19, 20, 21, 22, 23};
static const int PAUSED_FRAMES[] = {16};
static const int CELEBRATE_FRAMES[] = {24, 25, 26, 27, 28, 29, 30, 31};
static const int SLEEP_FRAMES[] = {32, 33, 34, 35, 36, 37, 38, 39};
static const int READY_FRAMES[] = {31, 30, 30, 30};
static const int DRAG_FRAMES[] = {8, 9, 10, 11, 12, 13, 14, 15};

static const AnimClip CLIPS[VISUAL_COUNT] = {
    [VISUAL_IDLE] = {IDLE_FRAMES, LENGTH(IDLE_FRAMES), 0, 5.0},
    [VISUAL_WORKING] = {WORKING_FRAMES, LENGTH(WORKING_FRAMES), 0, 6.0},
    [VISUAL_PAUSED] = {PAUSED_FRAMES, LENGTH(PAUSED_FRAMES), 0, 1.0},
    [VISUAL_CELEBRATE] = {CELEBRATE_FRAMES, LENGTH(CELEBRATE_FRAMES), 0, 10.0},
    [VISUAL_RESTING] = {SLEEP_FRAMES, LENGTH(SLEEP_FRAMES), 4, 3.0},
    [VISUAL_SLEEPING] = {SLEEP_FRAMES, LENGTH(SLEEP_FRAMES), 4, 2.0},
    [VISUAL_READY] = {READY_FRAMES, LENGTH(READY_FRAMES), 0, 3.0},
    [VISUAL_DRAG] = {DRAG_FRAMES, LENGTH(DRAG_FRAMES), 0, 10.0},
};

PetVisual anim_visual_for(const PetCore *core, int dragging,
                          double idle_seconds) {
  if (dragging) {
    return VISUAL_DRAG;
  }
  switch (core->state) {
  case STATE_WORKING:
    return core->is_paused ? VISUAL_PAUSED : VISUAL_WORKING;
  case STATE_CELEBRATE:
    return VISUAL_CELEBRATE;
  case STATE_RESTING:
    return VISUAL_RESTING;
  default:
    break;
  }
  if (idle_seconds > DROWSY_AFTER_SECONDS) {
    return VISUAL_SLEEPING;
  }
  return core->state == STATE_READY ? VISUAL_READY : VISUAL_IDLE;
}

void anim_play(AnimState *anim, PetVisual visual, double now) {
  anim->clip = &CLIPS[visual];
  anim->index = 0;
  anim->next_at = now + 1.0 / anim->clip->fps;
}

int anim_tick(AnimState *anim, double now) {
  if (!anim->clip || now < anim->next_at) {
    return 0;
  }
  int previous = anim_frame(anim);
  double step = 1.0 / anim->clip->fps;
  if (now - anim->next_at > 1.0) {
    anim->next_at = now;
  }
  while (now >= anim->next_at) {
    int next = anim->index + 1;
    anim->index = next < anim->clip->count ? next : anim->clip->loop_from;
    anim->next_at += step;
  }
  return anim_frame(anim) != previous;
}

int anim_frame(const AnimState *anim) {
  return anim->clip ? anim->clip->frames[anim->index] : 0;
}

double anim_fps(const AnimState *anim) {
  return anim->clip ? anim->clip->fps : 1.0;
}
