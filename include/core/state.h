#ifndef STATE_H
#define STATE_H

#define CELEBRATE_SECONDS 2.4
#define REST_SECONDS 300

typedef enum {
  STATE_IDLE,
  STATE_WORKING,
  STATE_CELEBRATE,
  STATE_RESTING,
  STATE_READY
} PetState;

typedef struct {
  PetState state;
  double duration;
  double deadline;
  double remaining;
  int is_paused;
} PetCore;

void pet_init(PetCore *core);
void pet_start_session(PetCore *core, int seconds);
void pet_toggle_pause(PetCore *core);
void pet_cancel_session(PetCore *core);
int pet_tick(PetCore *core);
double pet_remaining(const PetCore *core);
double pet_progress(const PetCore *core);
int pet_can_start(const PetCore *core);
int pet_can_cancel(const PetCore *core);

#endif
