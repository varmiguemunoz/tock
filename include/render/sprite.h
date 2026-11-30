#ifndef SPRITE_H
#define SPRITE_H

#define PET_FRAME_W 56
#define PET_FRAME_H 44
#define PET_COLUMNS 8
#define PET_ROWS 5
#define PET_SCALE 2

typedef struct {
  int frame_width;
  int frame_height;
  int columns;
  int rows;
  int total_frames;
} SpriteSheet;

void sprite_init(SpriteSheet *sheet, int frame_width, int frame_height,
                 int columns, int rows);
void sprite_frame_origin(const SpriteSheet *sheet, int index, int *x, int *y);

#endif
