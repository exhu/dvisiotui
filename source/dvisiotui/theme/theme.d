/// Theme: named style slots and glyph sets.
module dvisiotui.theme.theme;

import dvisiotui.color;
import dvisiotui.theme.frames;
public import dvisiotui.theme.frames;

@safe:

struct Theme
{
  string name = "custom";
  Glyphs glyphs;
  bool shadows = true;
  /// Use double frame for the focused/modal window (Turbo Vision style).
  bool doubleFrameActive = true;

  Style desktop;
  Style window; /// window interior (labels, text)
  Style frame;
  Style frameActive;
  Style title;
  Style shadow;
  Style button, buttonDefault, buttonFocus, buttonDisabled, buttonShadow;
  Style buttonHotkey;
  Style hotkey; /// hotkey letter in labels
  Style input, inputFocus, inputSelection;
  Style disabled;
  Style check, checkFocus, checkHotkey, checkDisabled; /// clusters
  Style listItem, listSelected, listFocused;
  Style scrollbar, scrollThumb;
  Style progress, progressDone;
  Style menu, menuSelected, menuHotkey, menuDisabled;
  Style status, statusHotkey;
}
