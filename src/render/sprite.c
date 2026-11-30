#include "render/sprite.h"

void sprite_init(SpriteSheet *sheet, int frame_width, int frame_height,
                 int columns, int rows) {
  sheet->frame_width = frame_width;
  sheet->frame_height = frame_height;
  sheet->columns = columns;
  sheet->rows = rows;
  sheet->total_frames = columns * rows;
}

void sprite_frame_origin(const SpriteSheet *sheet, int index, int *x, int *y) {
  *x = (index % sheet->columns) * sheet->frame_width;
  *y = (index / sheet->columns) * sheet->frame_height;
}
