/// Vertical scroll bar drawing and hit-testing helpers.
module dvisiotui.ui.widgets.scrollbar;

import dvisiotui.ui.widget;
import std.algorithm : max, min;

@safe:

/// Draw a vertical scrollbar in column x, rows y..y+h.
void drawVScroll(Canvas c, Context ctx, int x, int y, int h, int top,
  int total, int page)
{
  auto g = ctx.theme.glyphs;
  if (h < 2)
    return;
  c.put(x, y, g.scrollUp, ctx.theme.scrollbar);
  c.put(x, y + h - 1, g.scrollDown, ctx.theme.scrollbar);
  foreach (i; 1 .. h - 1)
    c.put(x, y + i, g.scrollTrack, ctx.theme.scrollbar);
  if (total > page && h > 2)
  {
    immutable track = h - 2;
    immutable pos = (total - page) <= 0 ? 0 : cast(int)(
        cast(long) top * (track - 1) / (total - page));
    c.put(x, y + 1 + max(0, min(track - 1, pos)), g.scrollThumb, ctx.theme
        .scrollThumb);
  }
}

/// New top position after clicking/dragging at row `my` of a scrollbar spanning
/// y0..y0+h.
int vscrollClick(int y0, int h, int my, int total, int page, int top,
  bool dragging)
{
  immutable maxTop = max(0, total - page);
  if (!dragging)
  {
    if (my <= y0)
      return max(0, top - 1);
    if (my >= y0 + h - 1)
      return min(maxTop, top + 1);
  }
  immutable track = max(1, h - 3);
  immutable t = max(0, min(track, my - y0 - 1));
  return cast(int)(cast(long) t * maxTop / track);
}
