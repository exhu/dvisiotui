/// Label, Separator, Button, Checkbox, RadioGroup, ProgressBar.
module dvisiotui.ui.widgets.basic;

import dvisiotui.ui.widget;
import dvisiotui.model.models;
import std.algorithm : max, min;
import std.string : split, splitLines;

@safe:

/// Static or model-bound text, with optional hotkey that focuses `target`.
final class Label : Widget
{
  string text;
  TextModel model;
  Widget target;
  bool hasStyle;
  Style style;

  this(string text, Widget target = null)
  {
    this.text = text;
    this.target = target;
    stretch = false;
  }

  this(TextModel m)
  {
    model = m;
    stretch = false;
  }

  private string current() const
  {
    return model !is null ? model.text : text;
  }

  override Size measure(Context ctx)
  {
    int w = 0, h = 0;
    foreach (l; current().splitLines())
    {
      w = max(w, parseMarkup(l).width);
      h++;
    }
    return Size(w, max(1, h));
  }

  override dchar hotkey() const
  {
    return target !is null ? parseMarkup(current()).hot : 0;
  }

  override void hotActivate(Context ctx, dchar lc)
  {
    if (target !is null)
      ctx.focus(target);
  }

  override void draw(Canvas c, Context ctx)
  {
    auto st = hasStyle ? style : ctx.theme.window;
    if (!enabled)
      st = ctx.theme.disabled;
    int y = rect.y;
    auto cl = c.clip;
    c.pushClip(rect);
    foreach (l; current().splitLines())
    {
      drawMarkup(c, rect.x, y++, parseMarkup(l), st,
          target !is null ? ctx.theme.hotkey : st);
    }
    c.popClip();
  }
}

/// Horizontal line.
final class Separator : Widget
{
  override Size measure(Context ctx)
  {
    return Size(1, 1);
  }

  override void draw(Canvas c, Context ctx)
  {
    foreach (x; rect.x .. rect.right)
      c.put(x, rect.y, ctx.theme.glyphs.single.h, ctx.theme.frame);
  }
}

final class Button : Widget
{
  string label;
  Markup mk;
  bool isDefault;
  /// If true, activating the button closes the enclosing dialog with result
  /// `id`.
  bool closes;
  ActionModel action;
  private bool pressed;

  this(string text, int id = 0, bool closes = false)
  {
    label = text;
    mk = parseMarkup(text);
    this.id = id;
    this.closes = closes;
    stretch = false;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override dchar hotkey() const
  {
    return mk.hot;
  }

  override Size measure(Context ctx)
  {
    return Size(max(10, mk.width + 4) + 1, 2);
  }

  void activate(Context ctx)
  {
    if (action !is null)
      action.trigger();
    ctx.activate(id);
    if (closes)
      ctx.closeDialog(id);
  }

  override void hotActivate(Context ctx, dchar lc)
  {
    ctx.focus(this);
    activate(ctx);
  }

  override bool handle(Context ctx, ref Event e)
  {
    if (e.type == Event.Type.key && !e.key.alt && !e.key.ctrl
        && (e.key.key == Key.enter
          || (e.key.key == Key.character && e.key.ch == ' ')))
    {
      activate(ctx);
      return true;
    }
    return false;
  }

  private Rect face() const
  {
    return Rect(rect.x, rect.y, max(1, rect.w - 1), 1);
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.button != 0)
      return false;
    final switch (m.kind)
    {
    case MouseKind.press:
      pressed = true;
      return true;
    case MouseKind.drag:
      pressed = face().contains(m.x, m.y);
      return true;
    case MouseKind.release:
      immutable fire = pressed && face().contains(m.x, m.y);
      pressed = false;
      if (fire)
        activate(ctx);
      return true;
    case MouseKind.move:
    case MouseKind.wheelUp:
    case MouseKind.wheelDown:
      return false;
    }
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    immutable focused = ctx.isFocused(this);
    auto st = !enabled ? t.buttonDisabled : focused ? t.buttonFocus
      : isDefault ? t.buttonDefault : t.button;
    auto hot = (focused || !enabled) ? st : t.buttonHotkey;
    immutable fw = max(1, rect.w - 1);
    immutable off = pressed ? 1 : 0;
    auto fr = Rect(rect.x + off, rect.y, fw, 1);
    if (pressed)
      c.fill(Rect(rect.x, rect.y, rect.w, 2), ' ', t.window);
    c.fill(fr, ' ', st);
    drawMarkup(c, fr.x + max(0, (fw - mk.width) / 2), fr.y, mk, st, hot);
    if (t.glyphs.buttonShadowRight == ' ')
    {
      c.put(fr.x, fr.y, '[', st);
      c.put(fr.right - 1, fr.y, ']', st);
    }
    else if (!pressed)
    {
      c.put(rect.x + fw, rect.y, t.glyphs.buttonShadowRight, t.buttonShadow);
      foreach (i; 1 .. fw + 1)
        c.put(rect.x + i, rect.y + 1, t.glyphs.buttonShadowBottom,
            t.buttonShadow);
    }
  }
}

final class Checkbox : Widget
{
  string label;
  Markup mk;
  BoolModel model;

  this(string text, BoolModel m = null)
  {
    label = text;
    mk = parseMarkup(text);
    model = m !is null ? m : new BoolModel;
    stretch = false;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override dchar hotkey() const
  {
    return mk.hot;
  }

  override Size measure(Context ctx)
  {
    return Size(4 + mk.width, 1);
  }

  override void hotActivate(Context ctx, dchar lc)
  {
    ctx.focus(this);
    model.toggle();
  }

  override bool handle(Context ctx, ref Event e)
  {
    if (e.type == Event.Type.key && e.key.key == Key.character
        && e.key.ch == ' ' && !e.key.ctrl && !e.key.alt)
    {
      model.toggle();
      return true;
    }
    return false;
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.kind == MouseKind.press && m.button == 0)
    {
      model.toggle();
      return true;
    }
    return m.kind == MouseKind.release;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    immutable focused = ctx.isFocused(this);
    auto st = !enabled ? t.checkDisabled : focused ? t.checkFocus : t.check;
    c.fill(Rect(rect.x, rect.y, rect.w, 1), ' ',
        enabled ? t.check : t.checkDisabled);
    auto box = model.value ? t.glyphs.checkOn : t.glyphs.checkOff;
    c.text(rect.x, rect.y, box, st);
    drawMarkup(c, rect.x + 4, rect.y, mk, st,
        (focused || !enabled) ? st : t.checkHotkey);
  }
}

/// Vertical group of mutually exclusive choices bound to a ChoiceModel.
final class RadioGroup : Widget
{
  Markup[] items;
  ChoiceModel model;

  this(const string[] labels, ChoiceModel m = null)
  {
    foreach (l; labels)
      items ~= parseMarkup(l);
    model = m !is null ? m : new ChoiceModel;
    stretch = false;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override dchar hotkey() const
  {
    return 0;
  }

  override bool hotkeyMatches(dchar lc) const
  {
    foreach (it; items)
      if (it.hot == lc)
        return true;
    return false;
  }

  override void hotActivate(Context ctx, dchar lc)
  {
    ctx.focus(this);
    foreach (i, it; items)
      if (it.hot == lc)
      {
        model.selected = cast(int) i;
        return;
      }
  }

  override Size measure(Context ctx)
  {
    int w = 0;
    foreach (it; items)
      w = max(w, it.width);
    return Size(4 + w, cast(int) items.length);
  }

  override bool handle(Context ctx, ref Event e)
  {
    if (e.type != Event.Type.key || e.key.alt || e.key.ctrl)
      return false;
    immutable n = cast(int) items.length;
    switch (e.key.key)
    {
    case Key.up:
      if (model.selected > 0)
      {
        model.selected = model.selected - 1;
        return true;
      }
      return false;
    case Key.down:
      if (model.selected < n - 1)
      {
        model.selected = model.selected + 1;
        return true;
      }
      return false;
    case Key.home:
      model.selected = 0;
      return true;
    case Key.end:
      model.selected = n - 1;
      return true;
    default:
      return false;
    }
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.kind == MouseKind.press && m.button == 0)
    {
      immutable i = m.y - rect.y;
      if (i >= 0 && i < items.length)
        model.selected = i;
      return true;
    }
    return m.kind == MouseKind.release;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    foreach (i, it; items)
    {
      immutable y = rect.y + cast(int) i;
      immutable sel = model.selected == cast(int) i;
      immutable hi = sel && ctx.isFocused(this);
      auto st = !enabled ? t.checkDisabled : hi ? t.checkFocus : t.check;
      c.fill(Rect(rect.x, y, rect.w, 1), ' ',
          enabled ? t.check : t.checkDisabled);
      c.text(rect.x, y, sel ? t.glyphs.radioOn : t.glyphs.radioOff, st);
      drawMarkup(c, rect.x + 4, y, it, st,
          (hi || !enabled) ? st : t.checkHotkey);
    }
  }
}

/// Horizontal progress bar bound to a ProgressModel.
final class ProgressBar : Widget
{
  ProgressModel model;
  bool showPercent = true;
  int prefWidth = 30;

  this(ProgressModel m = null)
  {
    model = m !is null ? m : new ProgressModel;
    weightX = 1;
  }

  override Size measure(Context ctx)
  {
    return Size(prefWidth, 1);
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    immutable w = rect.w;
    immutable filled = cast(int)(model.value * w + 0.5);
    string txt = model.label;
    if (txt.length == 0 && showPercent)
    {
      import std.format : format;

      txt = format("%d%%", cast(int)(model.value * 100 + 0.5));
    }
    immutable tw = textWidth(txt);
    immutable tx = rect.x + (w - tw) / 2;
    foreach (i; 0 .. w)
    {
      immutable done = i < filled;
      c.put(rect.x + i, rect.y, done ? t.glyphs.progressFull
          : t.glyphs.progressEmpty, done ? t.progressDone : t.progress);
    }
    // overlay text, inverted where over the filled part
    int cx = tx;
    foreach (dchar ch; txt)
    {
      immutable i = cx - rect.x;
      auto fillStyle = Style(t.progress.bg, t.progressDone.fg, Attr.bold | Attr
          .reverse);
      c.put(cx, rect.y, ch, i < filled ? fillStyle : t.progress.withAttr(Attr
          .bold));
      cx++;
    }
  }
}
