/// Frame and glyph sets.
module dvisiotui.theme.frames;

@safe:

/// Characters for drawing a rectangular frame.
struct FrameSet
{
  dchar tl, tr, bl, br, h, v;
  dchar teeL, teeR, teeT, teeB, cross;
}

/// All glyphs used by widgets, so an ASCII theme can swap them.
struct Glyphs
{
  FrameSet single, dbl;
  dchar shadowFill = ' ';
  dchar desktop = '░';
  dchar scrollUp = '▲', scrollDown = '▼', scrollLeft = '◄', scrollRight = '►';
  dchar scrollTrack = '░', scrollThumb = '█';
  dchar progressFull = '█', progressEmpty = '░';
  string checkOn = "[X]", checkOff = "[ ]";
  string radioOn = "(•)", radioOff = "( )";
  dchar buttonShadowRight = '▄', buttonShadowBottom = '▀';
  dchar listMarker = '►';
}

enum FrameSet unicodeSingle = FrameSet('┌', '┐', '└', '┘',
      '─', '│', '├', '┤', '┬', '┴', '┼');
enum FrameSet unicodeDouble = FrameSet('╔', '╗', '╚', '╝',
      '═', '║', '╠', '╣', '╦', '╩', '╬');
enum FrameSet asciiFrame = FrameSet('+', '+', '+', '+', '-', '|',
      '+', '+', '+', '+', '+');
enum FrameSet asciiDouble = FrameSet('+', '+', '+', '+', '=', '|',
      '+', '+', '+', '+', '+');

Glyphs unicodeGlyphs()
{
  Glyphs g;
  g.single = unicodeSingle;
  g.dbl = unicodeDouble;
  return g;
}

Glyphs asciiGlyphs()
{
  Glyphs g;
  g.single = asciiFrame;
  g.dbl = asciiDouble;
  g.desktop = '.';
  g.scrollUp = '^';
  g.scrollDown = 'v';
  g.scrollLeft = '<';
  g.scrollRight = '>';
  g.scrollTrack = ':';
  g.scrollThumb = '#';
  g.progressFull = '#';
  g.progressEmpty = '.';
  g.radioOn = "(*)";
  g.buttonShadowRight = ' ';
  g.buttonShadowBottom = ' ';
  g.listMarker = '>';
  return g;
}
