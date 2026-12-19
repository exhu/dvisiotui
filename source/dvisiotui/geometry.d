/// Basic integer geometry types.
module dvisiotui.geometry;

import std.algorithm : min, max;

@safe:

struct Point
{
  int x, y;
}

struct Size
{
  int w, h;
}

struct Rect
{
@safe pure nothrow @nogc:
  int x, y, w, h;

  @property int right() const
  {
    return x + w;
  }

  @property int bottom() const
  {
    return y + h;
  }

  @property bool empty() const
  {
    return w <= 0 || h <= 0;
  }

  @property Size size() const
  {
    return Size(w, h);
  }

  @property Point origin() const
  {
    return Point(x, y);
  }

  bool contains(int px, int py) const
  {
    return px >= x && py >= y && px < x + w && py < y + h;
  }

  bool contains(Point p) const
  {
    return contains(p.x, p.y);
  }

  Rect intersect(Rect o) const
  {
    immutable x0 = max(x, o.x), y0 = max(y, o.y);
    immutable x1 = min(right, o.right), y1 = min(bottom, o.bottom);
    if (x1 <= x0 || y1 <= y0)
      return Rect(x0, y0, 0, 0);
    return Rect(x0, y0, x1 - x0, y1 - y0);
  }

  /// Shrink on all sides.
  Rect inset(int l, int t, int r, int b) const
  {
    return Rect(x + l, y + t, max(0, w - l - r), max(0, h - t - b));
  }

  Rect inset(int n) const
  {
    return inset(n, n, n, n);
  }
}

unittest
{
  auto r = Rect(2, 2, 10, 5);
  assert(r.contains(2, 2) && !r.contains(12, 2));
  assert(r.intersect(Rect(5, 0, 3, 4)) == Rect(5, 2, 3, 2));
  assert(r.intersect(Rect(20, 0, 3, 4)).empty);
  assert(r.inset(1) == Rect(3, 3, 8, 3));
}
