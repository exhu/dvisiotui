/// Drop-down menu bar and status line.
module dvisiotui.ui.widgets.menubar;

import dvisiotui.ui.widget;
import std.algorithm : max, min;
import std.uni : toLower;

@safe:

struct MenuItem
{
  string text; /// supports ~hotkey~ markup
  int id; /// reported in `activated` event
  string shortcut; /// display only, e.g. "Ctrl+S"
  bool separator;
  bool enabled = true;

  static MenuItem sep()
  {
    MenuItem m;
    m.separator = true;
    return m;
  }
}

struct Menu
{
  string title; /// supports ~hotkey~ markup
  MenuItem[] items;
}

final class MenuBar : Widget
{
  Menu[] menus;
  private int openIdx = -1, sel;

  this(Menu[] m = null)
  {
    menus = m;
  }

  override Size measure(Context ctx)
  {
    return Size(1, 1);
  }

  bool isOpen() const
  {
    return openIdx >= 0;
  }

  void close()
  {
    openIdx = -1;
  }

  private int titleX(int i) const
  {
    int x = rect.x + 1;
    foreach (k; 0 .. i)
      x += parseMarkup(menus[k].title).width + 2;
    return x;
  }

  private Rect popupRect(int i) const
  {
    int w = 0;
    foreach (it; menus[i].items)
    {
      auto mk = parseMarkup(it.text);
      w = max(w,
          mk.width + (it.shortcut.length ? textWidth(it.shortcut) + 3 : 0));
    }
    return Rect(titleX(i), rect.y + 1, w + 4,
        cast(int) menus[i].items.length + 2);
  }

  void openMenu(int i)
  {
    openIdx = i;
    sel = 0;
    foreach (k, it; menus[i].items)
      if (!it.separator && it.enabled)
      {
        sel = cast(int) k;
        break;
      }
  }

  bool openByHotkey(Context ctx, dchar lc)
  {
    foreach (i, m; menus)
      if (parseMarkup(m.title).hot == lc)
      {
        openMenu(cast(int) i);
        return true;
      }
    return false;
  }

  private void step(int d)
  {
    auto its = menus[openIdx].items;
    immutable n = cast(int) its.length;
    foreach (_; 0 .. n)
    {
      sel = (sel + d + n) % n;
      if (!its[sel].separator && its[sel].enabled)
        return;
    }
  }

  private void choose(Context ctx, int i)
  {
    auto it = menus[openIdx].items[i];
    if (it.separator || !it.enabled)
      return;
    close();
    ctx.activate(it.id);
  }

  /// Key handling while open.
  bool handleKey(Context ctx, ref Event e)
  {
    if (e.type != Event.Type.key)
      return true;
    auto k = e.key;
    immutable n = cast(int) menus.length;
    switch (k.key)
    {
    case Key.escape:
    case Key.f10:
      close();
      break;
    case Key.left:
      openMenu((openIdx + n - 1) % n);
      break;
    case Key.right:
      openMenu((openIdx + 1) % n);
      break;
    case Key.up:
      step(-1);
      break;
    case Key.down:
      step(1);
      break;
    case Key.home:
      sel = cast(int) menus[openIdx].items.length - 1;
      step(1);
      break;
    case Key.end:
      sel = 0;
      step(-1);
      break;
    case Key.enter:
      choose(ctx, sel);
      break;
    case Key.character:
      if (!k.ctrl)
      {
        immutable lc = toLower(k.ch);
        foreach (i, it; menus[openIdx].items)
          if (parseMarkup(it.text).hot == lc)
          {
            choose(ctx, cast(int) i);
            break;
          }
      }
      break;
    default:
      break;
    }
    return true;
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.kind != MouseKind.press || m.button != 0)
      return isOpen();
    if (rect.contains(m.x, m.y))
    {
      foreach (i, mn; menus)
      {
        immutable x0 = titleX(cast(int) i), w = parseMarkup(mn.title).width + 2;
        if (m.x >= x0 && m.x < x0 + w)
        {
          if (openIdx == cast(int) i)
            close();
          else
            openMenu(cast(int) i);
          return true;
        }
      }
      close();
      return true;
    }
    if (isOpen())
    {
      auto pr = popupRect(openIdx);
      if (pr.contains(m.x, m.y))
      {
        immutable i = m.y - pr.y - 1;
        if (i >= 0 && i < menus[openIdx].items.length)
          choose(ctx, i);
        return true;
      }
      close();
      return true;
    }
    return false;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    c.fill(rect, ' ', t.menu);
    foreach (i, m; menus)
    {
      immutable x = titleX(cast(int) i);
      immutable on = openIdx == cast(int) i;
      auto mk = parseMarkup(m.title);
      auto st = on ? t.menuSelected : t.menu;
      c.fill(Rect(x, rect.y, mk.width + 2, 1), ' ', st);
      drawMarkup(c, x + 1, rect.y, mk, st, on ? st : t.menuHotkey);
    }
  }

  /// Draw the open drop-down on top of everything.
  void drawOverlay(Canvas c, Context ctx)
  {
    if (!isOpen())
      return;
    auto t = ctx.theme;
    auto pr = popupRect(openIdx);
    auto fs = t.glyphs.single;
    if (t.shadows)
    {
      c.restyle(Rect(pr.right, pr.y + 1, 2, pr.h), t.shadow);
      c.restyle(Rect(pr.x + 2, pr.bottom, pr.w, 1), t.shadow);
    }
    c.fill(pr, ' ', t.menu);
    drawFrame(c, pr, fs, t.menu);
    foreach (i, it; menus[openIdx].items)
    {
      immutable y = pr.y + 1 + cast(int) i;
      if (it.separator)
      {
        c.put(pr.x, y, fs.teeL, t.menu);
        c.put(pr.right - 1, y, fs.teeR, t.menu);
        foreach (x; pr.x + 1 .. pr.right - 1)
          c.put(x, y, fs.h, t.menu);
        continue;
      }
      immutable on = sel == cast(int) i;
      auto st = !it.enabled ? t.menuDisabled : on ? t.menuSelected : t.menu;
      c.fill(Rect(pr.x + 1, y, pr.w - 2, 1), ' ', st);
      drawMarkup(c, pr.x + 2, y, parseMarkup(it.text), st, (on
          || !it.enabled) ? st : t.menuHotkey);
      if (it.shortcut.length)
        c.text(pr.right - 2 - textWidth(it.shortcut), y, it.shortcut, st);
    }
  }
}

/// Draw a rectangular frame with the given glyph set.
void drawFrame(Canvas c, Rect r, FrameSet fs, Style st)
{
  if (r.w < 2 || r.h < 2)
    return;
  c.put(r.x, r.y, fs.tl, st);
  c.put(r.right - 1, r.y, fs.tr, st);
  c.put(r.x, r.bottom - 1, fs.bl, st);
  c.put(r.right - 1, r.bottom - 1, fs.br, st);
  foreach (x; r.x + 1 .. r.right - 1)
  {
    c.put(x, r.y, fs.h, st);
    c.put(x, r.bottom - 1, fs.h, st);
  }
  foreach (y; r.y + 1 .. r.bottom - 1)
  {
    c.put(r.x, y, fs.v, st);
    c.put(r.right - 1, y, fs.v, st);
  }
}

struct StatusItem
{
  string text; /// markup, e.g. "~F2~ Save"
  Key key; /// shortcut key (Key.none for none)
  int id;
}

final class StatusBar : Widget
{
  StatusItem[] items;
  /// Optional right-aligned info text.
  dvisiotui.model.models.TextModel info;
  private int[] xs;

  this(StatusItem[] it = null)
  {
    items = it;
  }

  override Size measure(Context ctx)
  {
    return Size(1, 1);
  }

  /// Id of the item whose shortcut matches, or -1.
  int keyId(KeyEvent k) const
  {
    if (k.key == Key.character || k.key == Key.none)
      return -1;
    foreach (it; items)
      if (it.key == k.key && !k.ctrl && !k.alt)
        return it.id;
    return -1;
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.kind != MouseKind.press)
      return false;
    int x = rect.x + 1;
    foreach (it; items)
    {
      immutable w = parseMarkup(it.text).width;
      if (m.x >= x && m.x < x + w)
      {
        ctx.activate(it.id);
        return true;
      }
      x += w + 3;
    }
    return false;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    c.fill(rect, ' ', t.status);
    int x = rect.x + 1;
    foreach (it; items)
    {
      x += drawMarkup(c, x, rect.y, parseMarkup(it.text), t.status, t
          .statusHotkey) + 3;
    }
    if (info !is null && info.text.length)
    {
      c.text(rect.right - 1 - textWidth(info.text), rect.y, info.text,
          t.status);
    }
  }
}

import dvisiotui.model.models;
