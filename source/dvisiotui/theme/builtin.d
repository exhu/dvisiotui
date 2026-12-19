/// Built-in themes.
module dvisiotui.theme.builtin;

import dvisiotui.color, dvisiotui.theme.theme, dvisiotui.theme.frames;

@safe:

/// Classic Turbo Vision palette, as in Borland Pascal 7 / Turbo C++ 3
/// (`cpAppColor`, "gray dialog" entries): blue-on-grey dotted desktop, grey
/// windows with white active frames, green buttons, cyan clusters and lists,
/// white-on-blue input lines. Bright colours, no bold.
Theme turboVision()
{
  alias C = Colors;
  Theme t;
  t.name = "Turbo Vision";
  t.glyphs = unicodeGlyphs();
  t.desktop = st(C.blue, C.lightGray); // 0x71 with '░'
  t.window = st(C.black, C.lightGray); // 0x70 static text
  t.frame = st(C.black, C.lightGray); // 0x70 frame passive
  t.frameActive = st(C.white, C.lightGray); // 0x7F frame active
  t.title = st(C.white, C.lightGray); // title in active frame colour
  t.shadow = st(C.darkGray, C.black); // 0x08
  t.button = st(C.black, C.green); // 0x20
  t.buttonDefault = st(C.lightCyan, C.green); // 0x2B
  t.buttonFocus = st(C.white, C.green); // 0x2F
  t.buttonDisabled = st(C.darkGray, C.lightGray); // 0x78
  t.buttonShadow = st(C.black, C.lightGray); // 0x70
  t.buttonHotkey = st(C.yellow, C.green); // 0x2E
  t.hotkey = st(C.yellow, C.lightGray); // 0x7E label shortcut
  t.input = st(C.white, C.blue); // 0x1F
  t.inputFocus = st(C.white, C.blue); // 0x1F
  t.inputSelection = st(C.white, C.green); // 0x2F
  t.disabled = st(C.darkGray, C.lightGray);
  t.check = st(C.black, C.cyan); // 0x30 cluster normal
  t.checkFocus = st(C.white, C.cyan); // 0x3F cluster selected
  t.checkHotkey = st(C.yellow, C.cyan); // 0x3E cluster shortcut
  t.checkDisabled = st(C.darkGray, C.cyan); // 0x38 cluster disabled
  t.listItem = st(C.black, C.cyan); // 0x30 list normal
  t.listSelected = st(C.yellow, C.cyan); // 0x3E list selected
  t.listFocused = st(C.white, C.green); // 0x2F list focused
  t.scrollbar = st(C.cyan, C.blue); // 0x13
  t.scrollThumb = st(C.cyan, C.blue); // 0x13
  t.progress = st(C.cyan, C.blue);
  t.progressDone = st(C.white, C.blue);
  t.menu = st(C.black, C.lightGray); // 0x70
  t.menuSelected = st(C.black, C.green); // 0x20
  t.menuHotkey = st(C.red, C.lightGray); // 0x74
  t.menuDisabled = st(C.darkGray, C.lightGray); // 0x78
  t.status = st(C.black, C.lightGray); // 0x70
  t.statusHotkey = st(C.red, C.lightGray); // 0x74
  return t;
}

/// Same colours with pure 7-bit frames and glyphs.
Theme turboVisionAscii()
{
  auto t = turboVision();
  t.name = "Turbo Vision (ASCII)";
  t.glyphs = asciiGlyphs();
  return t;
}

/// Black and white, no colour assumptions.
Theme monochrome()
{
  Theme t;
  t.name = "Monochrome";
  t.glyphs = asciiGlyphs();
  t.shadows = false;
  t.doubleFrameActive = false;
  auto n = Style.init;
  auto r = Style(Color.def, Color.def, Attr.reverse);
  auto b = Style(Color.def, Color.def, Attr.bold);
  t.desktop = n;
  t.window = n;
  t.frame = n;
  t.frameActive = b;
  t.title = b;
  t.shadow = n;
  t.button = n;
  t.buttonDefault = b;
  t.buttonFocus = r;
  t.buttonDisabled = Style(Color.def, Color.def, Attr.dim);
  t.buttonShadow = n;
  t.buttonHotkey = Style(Color.def, Color.def, Attr.underline);
  t.hotkey = Style(Color.def, Color.def, Attr.underline);
  t.input = Style(Color.def, Color.def, Attr.underline);
  t.inputFocus = b;
  t.inputSelection = r;
  t.disabled = Style(Color.def, Color.def, Attr.dim);
  t.check = n;
  t.checkFocus = r;
  t.checkHotkey = Style(Color.def, Color.def, Attr.underline);
  t.checkDisabled = Style(Color.def, Color.def, Attr.dim);
  t.listItem = n;
  t.listSelected = r;
  t.listFocused = r;
  t.scrollbar = n;
  t.scrollThumb = n;
  t.progress = n;
  t.progressDone = b;
  t.menu = r;
  t.menuSelected = n;
  t.menuHotkey = Style(Color.def, Color.def, Attr.reverse | Attr.underline);
  t.menuDisabled = Style(Color.def, Color.def, Attr.reverse | Attr.dim);
  t.status = r;
  t.statusHotkey = Style(Color.def, Color.def, Attr.reverse | Attr.bold);
  return t;
}

/// A dark modern-ish theme using RGB colours (needs true colour; downgraded
/// otherwise).
Theme midnight()
{
  auto t = turboVision();
  t.name = "Midnight";
  auto bg = Color.rgb(24, 26, 38), win = Color.rgb(40, 44, 62),
    fg = Color.rgb(205, 210, 230);
  auto acc = Color.rgb(90, 140, 255), inp = Color.rgb(20, 22, 32);
  t.desktop = st(Color.rgb(70, 74, 100), bg);
  t.window = st(fg, win);
  t.frame = st(acc, win);
  t.frameActive = st(Color.rgb(140, 180, 255), win, Attr.bold);
  t.title = st(Color.rgb(255, 220, 120), win, Attr.bold);
  t.shadow = st(Color.rgb(10, 10, 14), Color.rgb(10, 10, 14));
  t.button = st(fg, Color.rgb(60, 70, 110));
  t.buttonDefault = st(Colors.white, acc, Attr.bold);
  t.buttonFocus = st(Colors.black, Color.rgb(255, 220, 120), Attr.bold);
  t.buttonShadow = st(Color.rgb(10, 10, 14), win);
  t.buttonHotkey = st(Color.rgb(255, 220, 120), Color.rgb(60, 70, 110));
  t.hotkey = st(Color.rgb(255, 150, 100), win);
  t.input = st(fg, inp);
  t.inputFocus = st(Colors.white, inp);
  t.inputSelection = st(Colors.black, acc);
  t.disabled = st(Color.rgb(110, 114, 140), win);
  t.check = st(fg, win);
  t.checkFocus = st(Colors.black, acc);
  t.checkHotkey = st(Color.rgb(255, 150, 100), win);
  t.checkDisabled = st(Color.rgb(110, 114, 140), win);
  t.listItem = st(fg, inp);
  t.listSelected = st(Colors.white, Color.rgb(60, 70, 110));
  t.listFocused = st(Colors.black, acc);
  t.scrollbar = st(acc, inp);
  t.scrollThumb = st(acc, inp);
  t.progress = st(Color.rgb(90, 94, 120), inp);
  t.progressDone = st(acc, inp);
  t.menu = st(fg, Color.rgb(30, 32, 48));
  t.menuSelected = st(Colors.black, acc);
  t.menuHotkey = st(Color.rgb(255, 150, 100), Color.rgb(30, 32, 48));
  t.menuDisabled = st(Color.rgb(110, 114, 140), Color.rgb(30, 32, 48));
  t.status = st(fg, Color.rgb(30, 32, 48));
  t.statusHotkey = st(Color.rgb(255, 150, 100), Color.rgb(30, 32, 48));
  return t;
}

/// All built-in themes in display order.
Theme[] builtinThemes()
{
  return [turboVision(), turboVisionAscii(), monochrome(), midnight()];
}

/// Look up a built-in theme by canonical or display name (case-insensitive).
bool themeByName(string name, out Theme t)
{
  import std.uni : toLower;

  switch (name.toLower())
  {
  case "turbovision":
  case "turbo-vision":
  case "turbo_vision":
  case "turbo vision":
    t = turboVision();
    return true;
  case "turbovisionascii":
  case "turbo-vision-ascii":
  case "turbo_vision_ascii":
  case "turbo vision (ascii)":
  case "ascii":
    t = turboVisionAscii();
    return true;
  case "monochrome":
  case "mono":
    t = monochrome();
    return true;
  case "midnight":
    t = midnight();
    return true;
  default:
    return false;
  }
}
