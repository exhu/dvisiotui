/// Key and mouse event types.
module dvisiotui.input.keys;

enum Key : ubyte
{
  none,
  character,
  enter,
  tab,
  backtab,
  escape,
  backspace,
  del,
  insert,
  up,
  down,
  left,
  right,
  home,
  end,
  pageUp,
  pageDown,
  f1,
  f2,
  f3,
  f4,
  f5,
  f6,
  f7,
  f8,
  f9,
  f10,
  f11,
  f12,
}

enum Mod : ubyte
{
  none = 0,
  shift = 1,
  alt = 2,
  ctrl = 4
}

struct KeyEvent
{
  Key key;
  dchar ch; /// for Key.character: the (lower-case for Ctrl) character
  ubyte mods;

  bool ctrl() const @safe pure nothrow @nogc
  {
    return (mods & Mod.ctrl) != 0;
  }

  bool alt() const @safe pure nothrow @nogc
  {
    return (mods & Mod.alt) != 0;
  }

  bool shift() const @safe pure nothrow @nogc
  {
    return (mods & Mod.shift) != 0;
  }
  /// True for a plain printable character (no ctrl/alt).
  bool printable() const @safe pure nothrow @nogc
  {
    return key == Key.character && !ctrl && !alt && ch >= 32 && ch != 127;
  }

  bool isChar(dchar c, ubyte m) const @safe pure nothrow @nogc
  {
    return key == Key.character && ch == c && mods == m;
  }
}

enum MouseKind : ubyte
{
  press,
  release,
  drag,
  move,
  wheelUp,
  wheelDown
}

struct MouseEvent
{
  MouseKind kind;
  ubyte button; /// 0 left, 1 middle, 2 right
  int x, y; /// 0-based cell
  ubyte mods;
  int clicks = 1; /// 2 = double click (set by the application)
}
