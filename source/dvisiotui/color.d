/// Colours and text styles.
module dvisiotui.color;

@safe:

/// A terminal colour: default, one of 16 palette colours, or 24-bit RGB.
struct Color
{
@safe pure nothrow @nogc:
  /// 0 = terminal default, 1 = palette (index in `r`), 2 = RGB
  ubyte kind;
  ubyte r, g, b;

  static Color def()
  {
    return Color(0);
  }

  static Color idx(ubyte i)
  {
    return Color(1, i);
  }

  static Color rgb(ubyte r, ubyte g, ubyte b)
  {
    return Color(2, r, g, b);
  }
}

/// The 16 DOS/ANSI palette colours.
enum Colors : Color
{
  black = Color(1, 0),
  blue = Color(1, 1),
  green = Color(1, 2),
  cyan = Color(1, 3),
  red = Color(1, 4),
  magenta = Color(1, 5),
  brown = Color(1, 6),
  lightGray = Color(1, 7),
  darkGray = Color(1, 8),
  lightBlue = Color(1, 9),
  lightGreen = Color(1, 10),
  lightCyan = Color(1,
      11),
  lightRed = Color(1, 12),
  lightMagenta = Color(1, 13),
  yellow = Color(1, 14),
  white = Color(1, 15),
}

enum Attr : ubyte
{
  none = 0,
  bold = 1,
  underline = 2,
  reverse = 4,
  dim = 8
}

struct Style
{
@safe pure nothrow @nogc:
  Color fg;
  Color bg;
  ubyte attr;

  Style withFg(Color c) const
  {
    Style s = this;
    s.fg = c;
    return s;
  }

  Style withBg(Color c) const
  {
    Style s = this;
    s.bg = c;
    return s;
  }

  Style withAttr(Attr a) const
  {
    Style s = this;
    s.attr |= a;
    return s;
  }
}

/// Turbo-Vision style helper: fg on bg.
Style st(Color fg, Color bg, ubyte attr = 0)
{
  return Style(fg, bg, attr);
}
