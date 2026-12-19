/// Automatic layout containers: Box (HBox/VBox), Grid, Spacer.
module dvisiotui.ui.layout;

import dvisiotui.ui.widget;
import std.algorithm : max, min, sum;

@safe:

enum Align
{
  start,
  center,
  end
}

/// Distribute `avail` among items with preferred sizes `pref` and growth
/// `weight`.
int[] distribute(const int[] pref, const int[] weight, int avail, int gap)
{
  immutable n = cast(int) pref.length;
  auto sizes = pref.dup;
  if (n == 0)
    return sizes;
  int total = pref.sum + gap * (n - 1);
  int extra = avail - total;
  if (extra > 0)
  {
    immutable tw = weight.sum;
    if (tw > 0)
    {
      int given = 0, lastW = -1;
      foreach (i; 0 .. n)
        if (weight[i] > 0)
        {
          immutable g = extra * weight[i] / tw;
          sizes[i] += g;
          given += g;
          lastW = i;
        }
      if (lastW >= 0)
        sizes[lastW] += extra - given;
    }
  }
  else if (extra < 0)
  {
    int deficit = -extra;
    foreach_reverse (i; 0 .. n)
    {
      immutable take = min(deficit, max(0, sizes[i] - 1));
      sizes[i] -= take;
      deficit -= take;
      if (deficit == 0)
        break;
    }
  }
  return sizes;
}

/// Lays children in a row (HBox) or a column (VBox).
class Box : Container
{
  bool vertical;
  int gap;
  int padX, padY;
  Align mainAlign = Align.start;

  this(bool vertical, int gap = 0)
  {
    this.vertical = vertical;
    this.gap = gap;
  }

  /// Add a child; `weight` > 0 makes it absorb extra space along the main axis.
  T add(T : Widget)(T w, int weight = -1)
  {
    kids ~= w;
    w.parent = this;
    if (weight >= 0)
    {
      if (vertical)
        w.weightY = weight;
      else
        w.weightX = weight;
    }
    return w;
  }

  private Widget[] vis()
  {
    Widget[] r;
    foreach (k; kids)
      if (k.visible)
        r ~= k;
    return r;
  }

  override Size measure(Context ctx)
  {
    int main = 0, cross = 0, n = 0;
    foreach (k; vis())
    {
      auto s = k.measure(ctx);
      main += vertical ? s.h : s.w;
      cross = max(cross, vertical ? s.w : s.h);
      n++;
    }
    if (n > 1)
      main += gap * (n - 1);
    return vertical ? Size(cross + 2 * padX, main + 2 * padY) : Size(
        main + 2 * padX, cross + 2 * padY);
  }

  override void arrange(Rect r, Context ctx)
  {
    rect = r;
    auto inner = r.inset(padX, padY, padX, padY);
    auto ws = vis();
    int[] pref, weight;
    Size[] ps;
    foreach (k; ws)
    {
      auto s = k.measure(ctx);
      ps ~= s;
      pref ~= vertical ? s.h : s.w;
      weight ~= vertical ? k.weightY : k.weightX;
    }
    immutable avail = vertical ? inner.h : inner.w;
    auto sizes = distribute(pref, weight, avail, gap);
    int used = sizes.sum + (ws.length > 1 ? gap * cast(int)(ws.length - 1) : 0);
    int pos = vertical ? inner.y : inner.x;
    if (weight.sum == 0 && used < avail)
    {
      if (mainAlign == Align.center)
        pos += (avail - used) / 2;
      else if (mainAlign == Align.end)
        pos += avail - used;
    }
    foreach (i, k; ws)
    {
      immutable crossAvail = vertical ? inner.w : inner.h;
      immutable crossPref = vertical ? ps[i].w : ps[i].h;
      immutable cs = k.stretch ? crossAvail : min(crossPref, crossAvail);
      if (vertical)
        k.arrange(Rect(inner.x, pos, cs, sizes[i]), ctx);
      else
        k.arrange(Rect(pos, inner.y, sizes[i], cs), ctx);
      pos += sizes[i] + gap;
    }
  }
}

Box hbox(int gap = 1)
{
  return new Box(false, gap);
}

Box vbox(int gap = 0)
{
  return new Box(true, gap);
}

/// Table layout: children added row-major into `cols` columns.
class Grid : Container
{
  int cols;
  int gapX = 1, gapY = 0;
  this(int cols)
  {
    this.cols = cols;
  }

  override Size measure(Context ctx)
  {
    auto t = table(ctx);
    return Size(t.cw.sum + gapX * max(0, cast(int) t.cw.length - 1),
        t.rh.sum + gapY * max(0, cast(int) t.rh.length - 1));
  }

  private struct Table
  {
    int[] cw, rh, wx, wy;
    Size[] ps;
  }

  private Table table(Context ctx)
  {
    Table t;
    immutable n = cast(int) kids.length;
    immutable rows = (n + cols - 1) / cols;
    t.cw = new int[cols];
    t.wx = new int[cols];
    t.rh = new int[rows];
    t.wy = new int[rows];
    foreach (i, k; kids)
    {
      auto s = k.visible ? k.measure(ctx) : Size(0, 0);
      t.ps ~= s;
      immutable c = cast(int) i % cols, r = cast(int) i / cols;
      t.cw[c] = max(t.cw[c], s.w);
      t.rh[r] = max(t.rh[r], s.h);
      if (k.visible)
      {
        t.wx[c] = max(t.wx[c], k.weightX);
        t.wy[r] = max(t.wy[r], k.weightY);
      }
    }
    return t;
  }

  override void arrange(Rect r, Context ctx)
  {
    rect = r;
    auto t = table(ctx);
    auto cw = distribute(t.cw, t.wx, r.w, gapX);
    auto rh = distribute(t.rh, t.wy, r.h, gapY);
    int y = r.y;
    foreach (row; 0 .. cast(int) rh.length)
    {
      int x = r.x;
      foreach (col; 0 .. cols)
      {
        immutable i = row * cols + col;
        if (i < kids.length && kids[i].visible)
        {
          auto k = kids[i];
          immutable w = k.stretch ? cw[col] : min(t.ps[i].w, cw[col]);
          immutable h = k.stretch ? rh[row] : min(t.ps[i].h, rh[row]);
          k.arrange(Rect(x, y, w, h), ctx);
        }
        x += cw[col] + gapX;
      }
      y += rh[row] + gapY;
    }
  }

}

/// Empty flexible space.
final class Spacer : Widget
{
  int w, h;
  this(int w = 0, int h = 0, int weight = 0)
  {
    this.w = w;
    this.h = h;
    weightX = weight;
    weightY = weight;
    stretch = false;
  }

  override Size measure(Context ctx)
  {
    return Size(w, h);
  }

  override void draw(Canvas c, Context ctx)
  {
  }
}
