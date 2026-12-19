/// Desktop: tiled root, menu bar, status bar, one modal dialog; focus, hotkeys
/// and mouse routing.
module dvisiotui.ui.desktop;

import dvisiotui.ui.widget;
import dvisiotui.ui.pane;
import dvisiotui.ui.widgets.menubar;
import dvisiotui.ui.widgets.basic;
import std.algorithm : max, min;
import std.uni : toLower;

@safe:

final class Desktop : Widget
{
  /// Tiled content: a Pane or a tree of Splits.
  Widget root;
  MenuBar menu;
  StatusBar status;
  /// The current modal dialog, if any (only one at a time).
  Dialog modal;
  private Widget captured;
  private Widget prevFocus;

  override Size measure(Context ctx)
  {
    return Size(0, 0);
  }

  override Widget[] children()
  {
    Widget[] r;
    if (root)
      r ~= root;
    if (status)
      r ~= status;
    if (menu)
      r ~= menu;
    if (modal)
      r ~= modal;
    return r;
  }

  override void arrange(Rect r, Context ctx)
  {
    rect = r;
    int y0 = r.y, y1 = r.bottom;
    if (menu)
    {
      menu.arrange(Rect(r.x, r.y, r.w, 1), ctx);
      y0++;
    }
    if (status)
    {
      status.arrange(Rect(r.x, r.bottom - 1, r.w, 1), ctx);
      y1--;
    }
    if (root)
      root.arrange(Rect(r.x, y0, r.w, max(0, y1 - y0)), ctx);
    if (modal)
    {
      auto s = modal.measure(ctx);
      immutable w = min(s.w, max(10, r.w - 2)), h = min(s.h, max(4, r.h - 2));
      modal.arrange(Rect(r.x + (r.w - w) / 2, r.y + (r.h - h) / 2, w, h), ctx);
    }
  }

  private Widget[] ring()
  {
    Widget[] all, o;
    auto scope_ = modal !is null ? cast(Widget) modal : root;
    if (scope_ is null)
      return o;
    scope_.collectInto(all);
    foreach (w; all)
      if (w.focusable() && w.enabled && w.visible)
        o ~= w;
    return o;
  }

  private void ensureFocus(Context ctx)
  {
    auto r = ring();
    if (r.length == 0)
    {
      ctx.focused = null;
      return;
    }
    foreach (w; r)
      if (w is ctx.focused)
        return;
    ctx.focused = r[0];
  }

  /// Show a modal dialog (replaces any current one).
  void show(Dialog d, Context ctx)
  {
    if (modal !is null)
    {
      modal.done = true;
      modal.result = Id.cancel;
      close(ctx);
    }
    prevFocus = ctx.focused;
    d.done = false;
    d.result = Id.none;
    modal = d;
    ctx.focused = null;
    ensureFocus(ctx);
  }

  void close(Context ctx)
  {
    modal = null;
    captured = null;
    if (menu)
      menu.close();
    ctx.focused = prevFocus;
    prevFocus = null;
    ensureFocus(ctx);
  }

  void focusFirst(Context ctx)
  {
    ctx.focused = null;
    ensureFocus(ctx);
  }

  private void cycle(Context ctx, int d)
  {
    auto r = ring();
    if (r.length == 0)
      return;
    int i = 0;
    foreach (k, w; r)
      if (w is ctx.focused)
        i = cast(int) k;
    ctx.focused = r[(i + d + cast(int) r.length) % r.length];
  }

  /// Process an event; sets `e.handled` if consumed.
  void dispatch(Context ctx, ref Event e)
  {
    ensureFocus(ctx);
    if (e.type == Event.Type.key)
      dispatchKey(ctx, e);
    else if (e.type == Event.Type.mouse)
      dispatchMouse(ctx, e);
  }

  private void dispatchKey(Context ctx, ref Event e)
  {
    auto k = e.key;
    if (menu !is null && menu.isOpen())
    {
      menu.handleKey(ctx, e);
      e.handled = true;
      return;
    }
    if (k.alt && k.key == Key.character)
    {
      immutable lc = toLower(k.ch);
      Widget[] all;
      auto scope_ = modal !is null ? cast(Widget) modal : root;
      if (scope_ !is null)
        scope_.collectInto(all);
      foreach (w; all)
        if (w.enabled && w.visible && w.hotkeyMatches(lc))
        {
          w.hotActivate(ctx, lc);
          e.handled = true;
          return;
        }
      if (modal is null && menu !is null && menu.openByHotkey(ctx, lc))
      {
        e.handled = true;
        return;
      }
    }
    if (modal is null)
    {
      if (k.key == Key.f10 && menu !is null && menu.menus.length)
      {
        menu.openMenu(0);
        e.handled = true;
        return;
      }
      if (status !is null)
      {
        immutable sid = status.keyId(k);
        if (sid >= 0)
        {
          ctx.activate(sid);
          e.handled = true;
          return;
        }
      }
    }
    if (ctx.focused !is null && ctx.focused.handle(ctx, e))
    {
      e.handled = true;
      return;
    }
    if (modal !is null)
    {
      if (k.key == Key.enter && modal.defaultButton !is null)
      {
        modal.defaultButton.activate(ctx);
        e.handled = true;
        return;
      }
      if (k.key == Key.escape && modal.escCancels)
      {
        ctx.closeDialog(Id.cancel);
        e.handled = true;
        return;
      }
    }
    switch (k.key)
    {
    case Key.tab:
    case Key.down:
    case Key.right:
    case Key.f6:
      cycle(ctx, 1);
      e.handled = true;
      break;
    case Key.backtab:
    case Key.up:
    case Key.left:
      cycle(ctx, -1);
      e.handled = true;
      break;
    default:
      break;
    }
  }

  private void dispatchMouse(Context ctx, ref Event e)
  {
    auto m = e.mouse;
    immutable p = Point(m.x, m.y);
    if (captured !is null)
    {
      captured.handleMouse(ctx, m);
      if (m.kind == MouseKind.release)
        captured = null;
      e.handled = true;
      return;
    }
    if (menu !is null
        && (menu.isOpen() || (modal is null && menu.rect.contains(p))))
    {
      menu.handleMouse(ctx, m);
      e.handled = true;
      return;
    }
    if (modal !is null && !modal.rect.contains(p))
    {
      e.handled = true;
      return;
    } // swallow outside modal
    if (modal is null && status !is null && status.rect.contains(p))
    {
      status.handleMouse(ctx, m);
      e.handled = true;
      return;
    }
    Widget w = modal !is null ? modal.hit(p)
      : (root !is null ? root.hit(p) : null);
    if (w is null)
      return;
    if (m.kind == MouseKind.press)
    {
      if (w.focusable() && w.enabled)
        ctx.focused = w;
      if (w.handleMouse(ctx, m))
      {
        captured = w;
        e.handled = true;
      }
      return;
    }
    if (m.kind == MouseKind.wheelUp || m.kind == MouseKind.wheelDown)
    {
      for (Widget x = w; x !is null; x = x.parent)
        if (x.handleMouse(ctx, m))
        {
          e.handled = true;
          break;
        }
    }
  }

  /// Called after dispatch: close the modal if a widget asked.
  int takeClose(Context ctx)
  {
    if (!ctx.closeRequested)
      return -1;
    ctx.closeRequested = false;
    if (modal is null)
      return -1;
    immutable r = ctx.closeResult;
    modal.done = true;
    modal.result = r;
    close(ctx);
    return r;
  }

  override void draw(Canvas c, Context ctx)
  {
    c.fill(rect, ctx.theme.glyphs.desktop, ctx.theme.desktop);
    if (root)
      root.draw(c, ctx);
    if (status)
      status.draw(c, ctx);
    if (menu)
      menu.draw(c, ctx);
    if (modal)
      modal.draw(c, ctx);
    if (menu)
    {
      // An open menu owns the keyboard; hide the focused widget's cursor
      // (it would otherwise show through the drop-down).
      if (menu.isOpen())
        ctx.cursorVisible = false;
      menu.drawOverlay(c, ctx);
    }
  }
}
