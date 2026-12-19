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

/// Gruvbox Dark warm retro theme (RGB).
Theme gruvboxDark()
{
  auto t = turboVision();
  t.name = "Gruvbox Dark";
  auto bg0h = Color.rgb(29, 32, 33), bg0 = Color.rgb(40, 40, 40),
    bg1 = Color.rgb(60, 56, 54), bg2 = Color.rgb(80, 73, 69),
    bg3 = Color.rgb(102, 92, 84), gray = Color.rgb(146, 131, 116);
  auto fg = Color.rgb(235, 219, 178), fg0 = Color.rgb(251, 241, 199);
  auto yellow = Color.rgb(250, 189, 47), orange = Color.rgb(254, 128, 25),
    green = Color.rgb(184, 187, 38), aqua = Color.rgb(142, 192, 124);
  auto sh = Color.rgb(18, 18, 18);
  t.desktop = st(bg3, bg0);
  t.window = st(fg, bg1);
  t.frame = st(bg3, bg1);
  t.frameActive = st(yellow, bg1, Attr.bold);
  t.title = st(yellow, bg1, Attr.bold);
  t.shadow = st(sh, sh);
  t.button = st(fg, bg2);
  t.buttonDefault = st(bg0h, green, Attr.bold);
  t.buttonFocus = st(bg0h, yellow, Attr.bold);
  t.buttonDisabled = st(gray, bg1);
  t.buttonShadow = st(sh, bg1);
  t.buttonHotkey = st(orange, bg2);
  t.hotkey = st(orange, bg1);
  t.input = st(fg, bg0h);
  t.inputFocus = st(fg0, bg0h);
  t.inputSelection = st(bg0h, yellow);
  t.disabled = st(gray, bg1);
  t.check = st(fg, bg1);
  t.checkFocus = st(bg0h, aqua);
  t.checkHotkey = st(orange, bg1);
  t.checkDisabled = st(gray, bg1);
  t.listItem = st(fg, bg0h);
  t.listSelected = st(fg0, bg2);
  t.listFocused = st(bg0h, aqua);
  t.scrollbar = st(aqua, bg0h);
  t.scrollThumb = st(aqua, bg0h);
  t.progress = st(bg3, bg0h);
  t.progressDone = st(green, bg0h);
  t.menu = st(fg, bg0h);
  t.menuSelected = st(bg0h, yellow);
  t.menuHotkey = st(orange, bg0h);
  t.menuDisabled = st(gray, bg0h);
  t.status = st(fg, bg0h);
  t.statusHotkey = st(orange, bg0h);
  return t;
}

/// Catppuccin Mocha pastel dark theme (RGB).
Theme catppuccinMocha()
{
  auto t = turboVision();
  t.name = "Catppuccin Mocha";
  auto crust = Color.rgb(17, 17, 27), mantle = Color.rgb(24, 24, 37),
    base = Color.rgb(30, 30, 46), s0 = Color.rgb(49, 50, 68),
    s1 = Color.rgb(69, 71, 90), s2 = Color.rgb(88, 91, 112),
    ov0 = Color.rgb(108, 112, 134);
  auto text = Color.rgb(205, 214, 244), mauve = Color.rgb(203, 166, 247),
    lavender = Color.rgb(180, 190, 254), peach = Color.rgb(250, 179, 135),
    yellow = Color.rgb(249, 226, 175), blue = Color.rgb(137, 180, 250);
  t.desktop = st(s2, base);
  t.window = st(text, s0);
  t.frame = st(s2, s0);
  t.frameActive = st(mauve, s0, Attr.bold);
  t.title = st(yellow, s0, Attr.bold);
  t.shadow = st(crust, crust);
  t.button = st(text, s1);
  t.buttonDefault = st(crust, blue, Attr.bold);
  t.buttonFocus = st(crust, yellow, Attr.bold);
  t.buttonDisabled = st(ov0, s0);
  t.buttonShadow = st(crust, s0);
  t.buttonHotkey = st(peach, s1);
  t.hotkey = st(peach, s0);
  t.input = st(text, mantle);
  t.inputFocus = st(lavender, mantle);
  t.inputSelection = st(crust, mauve);
  t.disabled = st(ov0, s0);
  t.check = st(text, s0);
  t.checkFocus = st(crust, lavender);
  t.checkHotkey = st(peach, s0);
  t.checkDisabled = st(ov0, s0);
  t.listItem = st(text, mantle);
  t.listSelected = st(lavender, s1);
  t.listFocused = st(crust, blue);
  t.scrollbar = st(lavender, mantle);
  t.scrollThumb = st(lavender, mantle);
  t.progress = st(s1, mantle);
  t.progressDone = st(blue, mantle);
  t.menu = st(text, mantle);
  t.menuSelected = st(crust, blue);
  t.menuHotkey = st(peach, mantle);
  t.menuDisabled = st(ov0, mantle);
  t.status = st(text, mantle);
  t.statusHotkey = st(peach, mantle);
  return t;
}

/// Nord arctic dark theme (RGB).
Theme nord()
{
  auto t = turboVision();
  t.name = "Nord";
  auto n0 = Color.rgb(46, 52, 64), n1 = Color.rgb(59, 66, 82),
    n2 = Color.rgb(67, 76, 94), n3 = Color.rgb(76, 86, 106),
    dim = Color.rgb(97, 110, 136);
  auto n4 = Color.rgb(216, 222, 233), n6 = Color.rgb(236, 239, 244);
  auto n7 = Color.rgb(143, 188, 187), n8 = Color.rgb(136, 192, 208),
    n9 = Color.rgb(129, 161, 193), n13 = Color.rgb(235, 203, 139);
  auto sh = Color.rgb(30, 34, 42);
  t.desktop = st(n3, n0);
  t.window = st(n4, n1);
  t.frame = st(n3, n1);
  t.frameActive = st(n8, n1, Attr.bold);
  t.title = st(n8, n1, Attr.bold);
  t.shadow = st(sh, sh);
  t.button = st(n4, n2);
  t.buttonDefault = st(n0, n9, Attr.bold);
  t.buttonFocus = st(n0, n13, Attr.bold);
  t.buttonDisabled = st(dim, n1);
  t.buttonShadow = st(sh, n1);
  t.buttonHotkey = st(n13, n2);
  t.hotkey = st(n13, n1);
  t.input = st(n4, n0);
  t.inputFocus = st(n6, n0);
  t.inputSelection = st(n0, n8);
  t.disabled = st(dim, n1);
  t.check = st(n4, n1);
  t.checkFocus = st(n0, n8);
  t.checkHotkey = st(n13, n1);
  t.checkDisabled = st(dim, n1);
  t.listItem = st(n4, n0);
  t.listSelected = st(n6, n2);
  t.listFocused = st(n0, n8);
  t.scrollbar = st(n7, n0);
  t.scrollThumb = st(n7, n0);
  t.progress = st(n3, n0);
  t.progressDone = st(n8, n0);
  t.menu = st(n4, n1);
  t.menuSelected = st(n0, n8);
  t.menuHotkey = st(n13, n1);
  t.menuDisabled = st(dim, n1);
  t.status = st(n4, n1);
  t.statusHotkey = st(n13, n1);
  return t;
}

/// Solarized Light theme (RGB).
Theme solarizedLight()
{
  auto t = turboVision();
  t.name = "Solarized Light";
  auto base3 = Color.rgb(253, 246, 227), base2 = Color.rgb(238, 232, 213),
    base1 = Color.rgb(147, 161, 161), base0 = Color.rgb(131, 148, 150),
    base00 = Color.rgb(101, 123, 131), base01 = Color.rgb(88, 110, 117),
    base02 = Color.rgb(7, 54, 66);
  auto blue = Color.rgb(38, 139, 210), cyan = Color.rgb(42, 161, 152),
    orange = Color.rgb(203, 75, 22);
  t.desktop = st(base1, base2);
  t.window = st(base00, base3);
  t.frame = st(base0, base3);
  t.frameActive = st(blue, base3, Attr.bold);
  t.title = st(cyan, base3, Attr.bold);
  t.shadow = st(base00, base1);
  t.button = st(base01, base2);
  t.buttonDefault = st(base3, blue, Attr.bold);
  t.buttonFocus = st(base3, base02, Attr.bold);
  t.buttonDisabled = st(base1, base3);
  t.buttonShadow = st(base0, base3);
  t.buttonHotkey = st(orange, base2);
  t.hotkey = st(orange, base3);
  t.input = st(base01, base2);
  t.inputFocus = st(base02, base2);
  t.inputSelection = st(base3, blue);
  t.disabled = st(base1, base3);
  t.check = st(base00, base3);
  t.checkFocus = st(base3, blue);
  t.checkHotkey = st(orange, base3);
  t.checkDisabled = st(base1, base3);
  t.listItem = st(base01, base2);
  t.listSelected = st(base02, base1);
  t.listFocused = st(base3, blue);
  t.scrollbar = st(cyan, base2);
  t.scrollThumb = st(blue, base2);
  t.progress = st(base1, base2);
  t.progressDone = st(blue, base2);
  t.menu = st(base01, base2);
  t.menuSelected = st(base3, blue);
  t.menuHotkey = st(orange, base2);
  t.menuDisabled = st(base1, base2);
  t.status = st(base01, base2);
  t.statusHotkey = st(orange, base2);
  return t;
}

/// Retro monochrome amber phosphor CRT theme (RGB).
Theme amberCrt()
{
  auto t = turboVision();
  t.name = "Amber CRT";
  auto bg = Color.rgb(16, 10, 0), win = Color.rgb(26, 16, 0),
    inp = Color.rgb(10, 6, 0), dim = Color.rgb(110, 66, 0),
    mid = Color.rgb(184, 112, 0), amber = Color.rgb(255, 176, 0),
    bright = Color.rgb(255, 220, 115), sh = Color.rgb(0, 0, 0);
  t.desktop = st(dim, bg);
  t.window = st(amber, win);
  t.frame = st(mid, win);
  t.frameActive = st(bright, win, Attr.bold);
  t.title = st(bright, win, Attr.bold);
  t.shadow = st(dim, sh);
  t.button = st(amber, win);
  t.buttonDefault = st(inp, amber, Attr.bold);
  t.buttonFocus = st(inp, bright, Attr.bold);
  t.buttonDisabled = st(dim, win);
  t.buttonShadow = st(sh, win);
  t.buttonHotkey = st(bright, win, Attr.underline);
  t.hotkey = st(bright, win, Attr.underline);
  t.input = st(amber, inp);
  t.inputFocus = st(bright, inp);
  t.inputSelection = st(inp, amber);
  t.disabled = st(dim, win);
  t.check = st(amber, win);
  t.checkFocus = st(inp, amber);
  t.checkHotkey = st(bright, win, Attr.underline);
  t.checkDisabled = st(dim, win);
  t.listItem = st(amber, inp);
  t.listSelected = st(bright, dim);
  t.listFocused = st(inp, amber);
  t.scrollbar = st(mid, inp);
  t.scrollThumb = st(amber, inp);
  t.progress = st(dim, inp);
  t.progressDone = st(amber, inp);
  t.menu = st(amber, bg);
  t.menuSelected = st(inp, amber);
  t.menuHotkey = st(bright, bg, Attr.underline);
  t.menuDisabled = st(dim, bg);
  t.status = st(amber, bg);
  t.statusHotkey = st(bright, bg, Attr.underline);
  return t;
}

/// All built-in themes in display order.
Theme[] builtinThemes()
{
  return [
    turboVision(), turboVisionAscii(), monochrome(), midnight(),
    gruvboxDark(), catppuccinMocha(), nord(), solarizedLight(), amberCrt()
  ];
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
  case "gruvboxdark":
  case "gruvbox-dark":
  case "gruvbox_dark":
  case "gruvbox dark":
  case "gruvbox":
    t = gruvboxDark();
    return true;
  case "catppuccinmocha":
  case "catppuccin-mocha":
  case "catppuccin_mocha":
  case "catppuccin mocha":
  case "catppuccin":
  case "mocha":
    t = catppuccinMocha();
    return true;
  case "nord":
    t = nord();
    return true;
  case "solarizedlight":
  case "solarized-light":
  case "solarized_light":
  case "solarized light":
  case "solarized":
    t = solarizedLight();
    return true;
  case "ambercrt":
  case "amber-crt":
  case "amber_crt":
  case "amber crt":
  case "amber":
    t = amberCrt();
    return true;
  default:
    return false;
  }
}
