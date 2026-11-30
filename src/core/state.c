#include "core/state.h"

#include "core/timer.h"

static void enter_state(PetCore *core, PetState state, double seconds,
                        double now) {
  core->state = state;
  core->duration = seconds;
  core->remaining = seconds;
  core->deadline = now + seconds;
  core->is_paused = 0;
}

void pet_init(PetCore *core) {
  enter_state(core, STATE_IDLE, 0, monotonic_now());
}

void pet_start_session(PetCore *core, int seconds) {
  if (!pet_can_start(core) || seconds <= 0) {
    return;
  }
  enter_state(core, STATE_WORKING, seconds, monotonic_now());
}

void pet_toggle_pause(PetCore *core) {
  if (core->state != STATE_WORKING) {
    return;
  }
  double now = monotonic_now();
  if (core->is_paused) {
    core->deadline = now + core->remaining;
  } else {
    core->remaining = core->deadline - now;
  }
  core->is_paused = !core->is_paused;
}

void pet_cancel_session(PetCore *core) {
  if (pet_can_cancel(core)) {
    pet_init(core);
  }
}

int pet_tick(PetCore *core) {
  if (core->is_paused || core->duration <= 0) {
    return 0;
  }
  double now = monotonic_now();
  core->remaining = core->deadline - now;
  if (core->remaining > 0) {
    return 0;
  }
  switch (core->state) {
  case STATE_WORKING:
    enter_state(core, STATE_CELEBRATE, CELEBRATE_SECONDS, now);
    return 1;
  case STATE_CELEBRATE:
    enter_state(core, STATE_RESTING, REST_SECONDS, now);
    return 1;
  case STATE_RESTING:
    enter_state(core, STATE_READY, 0, now);
    return 1;
  default:
    return 0;
  }
}

double pet_remaining(const PetCore *core) {
  return core->remaining > 0 ? core->remaining : 0;
}

double pet_progress(const PetCore *core) {
  if (core->duration <= 0) {
    return 0;
  }
  return 1.0 - pet_remaining(core) / core->duration;
}

int pet_can_start(const PetCore *core) {
  return core->state == STATE_IDLE || core->state == STATE_READY;
}

int pet_can_cancel(const PetCore *core) { return core->state == STATE_WORKING; }
