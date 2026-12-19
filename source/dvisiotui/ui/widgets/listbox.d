/// Scrolling list box bound to a ListModel.
module dvisiotui.ui.widgets.listbox;

import dvisiotui.ui.widget;
import dvisiotui.model.models;
import dvisiotui.ui.widgets.scrollbar;
import std.algorithm : max, min;
import std.uni : toLower;

@safe:

final class ListBox : Widget
{
  ListModel model;
  int prefWidth = 24, prefHeight = 8;
  private int lastSel = -1;
  private bool dragBar;

  this(ListModel m = null)
  {
    model = m !is null ? m : new ListModel;
    weightX = 1;
    weightY = 1;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override Size measure(Context ctx)
  {
    return Size(prefWidth, prefHeight);
  }

  private int page() const
  {
    return max(1, rect.h);
  }

  private bool hasBar() const
  {
    return model.length > rect.h && rect.h >= 3;
  }

  private void ensureVisible()
  {
    auto s = model.selected;
    if (s < model.top)
      model.top = s;
    else if (s >= model.top + page)
      model.top = s - page + 1;
    model.top = max(0, min(model.top, max(0, model.length - page)));
  }

  private void select(int i)
  {
    model.selected = i;
    ensureVisible();
  }

  override bool handle(Context ctx, ref Event e)
  {
    if (e.type != Event.Type.key || e.key.ctrl || e.key.alt)
      return false;
    switch (e.key.key)
    {
    case Key.up:
      select(model.selected - 1);
      return true;
    case Key.down:
      select(model.selected + 1);
      return true;
    case Key.pageUp:
      select(model.selected - page + 1);
      return true;
    case Key.pageDown:
      select(model.selected + page - 1);
      return true;
    case Key.home:
      select(0);
      return true;
    case Key.end:
      select(model.length - 1);
      return true;
    case Key.enter:
      if (model.length)
        ctx.activate(id);
      return true;
    case Key.character:
      if (!e.key.printable)
        return false;
      immutable ch = toLower(e.key.ch);
      immutable n = model.length;
      foreach (k; 1 .. n + 1)
      {
        immutable i = (model.selected + k) % n;
        auto s = model.items[i];
        if (s.length && toLower(s[0]) == ch)
        {
          select(i);
          return true;
        }
      }
      return true;
    default:
      return false;
    }
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.kind == MouseKind.wheelUp)
    {
      model.top = max(0, model.top - 3);
      return true;
    }
    if (m.kind == MouseKind.wheelDown)
    {
      model.top = max(0, min(model.top + 3, model.length - page));
      return true;
    }
    if (m.button != 0)
      return false;
    immutable onBar = hasBar() && m.x == rect.right - 1;
    if (m.kind == MouseKind.press)
    {
      dragBar = onBar;
      if (onBar)
      {
        model.top = vscrollClick(rect.y, rect.h, m.y, model.length,
            page, model.top, false);
        return true;
      }
      pick(ctx, m);
      if (m.clicks >= 2 && model.length)
        ctx.activate(id);
      return true;
    }
    if (m.kind == MouseKind.drag)
    {
      if (dragBar)
        model.top = vscrollClick(rect.y, rect.h, m.y, model.length,
            page, model.top, true);
      else
      {
        immutable i = model.top + (min(max(m.y, rect.y), rect.bottom - 1) - rect
            .y);
        model.selected = i;
        ensureVisible();
      }
      return true;
    }
    return m.kind == MouseKind.release;
  }

  private void pick(Context ctx, ref MouseEvent m)
  {
    immutable i = model.top + (m.y - rect.y);
    if (i < model.length)
      model.selected = i;
    lastSel = model.selected;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    if (model.selected != lastSel)
    {
      lastSel = model.selected;
      ensureVisible();
    }
    model.top = max(0, min(model.top, max(0, model.length - page)));
    immutable focused = ctx.isFocused(this);
    immutable bar = hasBar();
    immutable w = rect.w - (bar ? 1 : 0);
    foreach (row; 0 .. rect.h)
    {
      immutable i = model.top + row;
      immutable y = rect.y + row;
      if (i >= model.length)
      {
        c.fill(Rect(rect.x, y, w, 1), ' ', t.listItem);
        continue;
      }
      immutable sel = i == model.selected;
      auto st = sel ? (focused ? t.listFocused : t.listSelected) : t.listItem;
      c.fill(Rect(rect.x, y, w, 1), ' ', st);
      c.pushClip(Rect(rect.x, y, w, 1));
      c.text(rect.x + 1, y, model.items[i], st);
      c.popClip();
    }
    if (bar)
      drawVScroll(c, ctx, rect.right - 1, rect.y, rect.h, model.top,
          model.length, page);
  }
}
