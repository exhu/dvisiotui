/// Cell buffer, clipping canvas and differential flushing.
module dvisiotui.screen;

import dvisiotui.geometry, dvisiotui.color;
import std.array : appender, Appender;
import std.conv : to;
import std.algorithm : min, max;

/// Display width of a code point (0 combining, 2 wide, 1 otherwise).
int charWidth(dchar c) @safe pure nothrow @nogc
{
  if (c < 0x300)
    return 1;
  if ((c >= 0x300 && c <= 0x36F) || (c >= 0x200B && c <= 0x200F)
      || (c >= 0xFE00 && c <= 0xFE0F))
    return 0;
  if ((c >= 0x1100 && c <= 0x115F) || (c >= 0x2E80 && c <= 0xA4CF)
      || (c >= 0xAC00 && c <= 0xD7A3) || (c >= 0xF900 && c <= 0xFAFF)
      || (c >= 0xFE30 && c <= 0xFE6F) || (c >= 0xFF00 && c <= 0xFF60)
      || (c >= 0xFFE0 && c <= 0xFFE6) || (c >= 0x1F300 && c <= 0x1F64F)
      || (c >= 0x20000 && c <= 0x3FFFD))
    return 2;
  return 1;
}

/// Display width of a string.
int textWidth(const(char)[] s) @safe pure
{
  int w;
  foreach (dchar c; s)
    w += charWidth(c);
  return w;
}

struct Cell
{
  dchar ch = ' ';
  Style style;
  bool opEquals(const Cell o) const @safe pure nothrow @nogc
  {
    return ch == o.ch && style == o.style;
  }
}

/// A drawing surface with an origin-less (absolute) coordinate system and a
/// clip rectangle.
final class Canvas
{
  int width, height;
  Cell[] cells;
  private Rect[] clipStack;
  Rect clip;

  this(int w, int h) @safe
  {
    resize(w, h);
  }

  void resize(int w, int h) @safe
  {
    width = max(w, 0);
    height = max(h, 0);
    cells = new Cell[width * height];
    clip = Rect(0, 0, width, height);
    clipStack.length = 0;
  }

  void pushClip(Rect r) @safe
  {
    clipStack ~= clip;
    clip = clip.intersect(r);
  }

  void popClip() @safe
  {
    clip = clipStack[$ - 1];
    clipStack.length--;
  }

  Cell get(int x, int y) const @safe
  {
    return cells[y * width + x];
  }

  void put(int x, int y, dchar ch, Style s) @safe
  {
    if (!clip.contains(x, y))
      return;
    cells[y * width + x] = Cell(ch, s);
  }

  /// Write a string; returns number of columns advanced.
  int text(int x, int y, const(char)[] str, Style s) @safe
  {
    int cx = x;
    foreach (dchar c; str)
    {
      immutable w = charWidth(c);
      if (w == 0)
        continue;
      put(cx, y, c, s);
      if (w == 2)
        put(cx + 1, y, '\0', s);
      cx += w;
    }
    return cx - x;
  }

  void fill(Rect r, dchar ch, Style s) @safe
  {
    auto rr = r.intersect(clip);
    foreach (yy; rr.y .. rr.bottom)
      foreach (xx; rr.x .. rr.right)
        cells[yy * width + xx] = Cell(ch, s);
  }

  /// Re-style existing cells (used for shadows) keeping characters.
  void restyle(Rect r, Style s) @safe
  {
    auto rr = r.intersect(clip);
    foreach (yy; rr.y .. rr.bottom)
      foreach (xx; rr.x .. rr.right)
        cells[yy * width + xx].style = s;
  }

  /// Plain text of one row (for tests).
  string rowText(int y) const @safe
  {
    dchar[] r;
    foreach (x; 0 .. width)
      if (cells[y * width + x].ch != '\0')
        r ~= cells[y * width + x].ch;
    return r.to!string;
  }
}

/// Renders a Canvas to ANSI escape output, emitting only differences from the
/// last frame.
final class Flusher
{
  private Cell[] front;
  private int fw, fh;
  bool trueColor = true;
  bool color256 = true;

  /// Force full redraw next time.
  void invalidate() @safe
  {
    fw = fh = -1;
  }

  string flush(const Canvas c) @safe
  {
    auto o = appender!string();
    bool full = fw != c.width || fh != c.height;
    if (full)
    {
      front = new Cell[c.width * c.height];
      foreach (ref f; front)
        f.ch = dchar.max; // never equal
      fw = c.width;
      fh = c.height;
      o ~= "\x1b[0m\x1b[2J";
    }
    Style cur;
    bool curValid = false;
    int cx = -1, cy = -1;
    foreach (y; 0 .. c.height)
    {
      foreach (x; 0 .. c.width)
      {
        immutable i = y * c.width + x;
        auto cell = c.cells[i];
        if (cell.ch == '\0')
        {
          front[i] = cell;
          continue;
        }
        if (front[i] == cell)
          continue;
        front[i] = cell;
        if (cx != x || cy != y)
        {
          o ~= "\x1b[" ~ (y + 1).to!string ~ ";" ~ (x + 1).to!string ~ "H";
        }
        if (!curValid || cur != cell.style)
        {
          sgr(o, cell.style);
          cur = cell.style;
          curValid = true;
        }
        o ~= cell.ch;
        cx = x + charWidth(cell.ch);
        cy = y;
      }
    }
    if (curValid)
      o ~= "\x1b[0m";
    return o.data;
  }

  private void sgr(ref Appender!string o, Style s) @safe
  {
    o ~= "\x1b[0";
    if (s.attr & Attr.bold)
      o ~= ";1";
    if (s.attr & Attr.dim)
      o ~= ";2";
    if (s.attr & Attr.underline)
      o ~= ";4";
    if (s.attr & Attr.reverse)
      o ~= ";7";
    color(o, s.fg, false);
    color(o, s.bg, true);
    o ~= "m";
  }

  private void color(ref Appender!string o, Color c, bool bg) @safe
  {
    final switch (c.kind)
    {
    case 0:
      break;
    case 1:
      // Palette indices are in DOS/VGA order (1 = blue, 4 = red); ANSI SGR
      // swaps those bits (1 = red, 4 = blue).
      static immutable ubyte[8] dosToAnsi = [0, 4, 2, 6, 1, 5, 3, 7];
      immutable a = dosToAnsi[c.r & 7];
      if (c.r < 8)
        o ~= ";" ~ ((bg ? 40 : 30) + a).to!string;
      else
        o ~= ";" ~ ((bg ? 100 : 90) + a).to!string;
      break;
    case 2:
      if (trueColor)
        o ~= (bg ? ";48;2;" : ";38;2;") ~ c.r.to!string ~ ";"
          ~ c.g.to!string ~ ";" ~ c.b.to!string;
      else
        o ~= (bg ? ";48;5;" : ";38;5;") ~ rgbTo256(c).to!string;
      break;
    }
  }

  private static int rgbTo256(Color c) @safe pure nothrow @nogc
  {
    int q(int v)
    {
      return v < 48 ? 0 : v < 115 ? 1 : (v - 35) / 40;
    }

    return 16 + 36 * q(c.r) + 6 * q(c.g) + q(c.b);
  }
}

unittest
{
  auto c = new Canvas(10, 3);
  c.text(1, 1, "héllo", Style.init);
  assert(c.rowText(1) == " héllo    ");
  c.pushClip(Rect(0, 0, 3, 3));
  c.text(0, 2, "abcdef", Style.init);
  c.popClip();
  assert(c.rowText(2) == "abc       ");
  auto f = new Flusher;
  auto s1 = f.flush(c);
  assert(s1.length > 0);
  assert(f.flush(c).length == 0);
  c.put(0, 0, 'X', Style.init);
  auto s2 = f.flush(c);
  assert(s2.length > 0 && s2.length < 30);
}

unittest
{
  import std.algorithm.searching : canFind;

  // DOS palette indices must map to the matching ANSI colours.
  auto c = new Canvas(3, 1);
  c.put(0, 0, 'a', st(Colors.red, Colors.blue));
  c.put(1, 0, 'b', st(Colors.yellow, Colors.cyan));
  c.put(2, 0, 'c', st(Colors.lightRed, Colors.brown));
  auto s = (new Flusher).flush(c);
  assert(s.canFind("\x1b[0;31;44ma"));
  assert(s.canFind("\x1b[0;93;46mb"));
  assert(s.canFind("\x1b[0;91;43mc"));
}
