/// Panes (framed containers), dialogs and split containers.
module dvisiotui.ui.pane;

import dvisiotui.ui.widget;
import dvisiotui.ui.layout;
import dvisiotui.ui.widgets.basic;
import dvisiotui.ui.widgets.menubar : drawFrame;
import std.algorithm : max, min;

@safe:

/// Conventional dialog result / button ids. Use values >= 100 for application
/// ids.
enum Id : int
{
  none = 0,
  ok = 1,
  cancel = 2,
  yes = 3,
  no = 4,
  close = 5
}

/// A framed container with a title and a single child.
class Pane : Container
{
  string title;
  Widget child;
  int padX = 1, padY = 0;

  this(string title, Widget child = null)
  {
    this.title = title;
    if (child !is null)
      setChild(child);
    weightX = weightY = 1;
  }

  void setChild(Widget w)
  {
    kids = [w];
    child = w;
    w.parent = this;
  }

  override Size measure(Context ctx)
  {
    auto s = child !is null ? child.measure(ctx) : Size(0, 0);
    return Size(max(s.w + 2 + 2 * padX, textWidth(title) + 8),
      s.h + 2 + 2 * padY);
  }

  override void arrange(Rect r, Context ctx)
  {
    rect = r;
    if (child !is null)
      child.arrange(r.inset(1 + padX, 1 + padY, 1 + padX, 1 + padY), ctx);
  }

  bool isActive(Context ctx)
  {
    return ctx.focused !is null && isAncestorOf(ctx.focused);
  }

  protected void drawFrameAndTitle(Canvas c, Context ctx, bool active)
  {
    auto t = ctx.theme;
    c.fill(rect, ' ', t.window);
    auto fs = (active && t.doubleFrameActive) ? t.glyphs.dbl : t.glyphs.single;
    drawFrame(c, rect, fs, active ? t.frameActive : t.frame);
    if (title.length && rect.w > 6)
    {
      auto tt = " " ~ title ~ " ";
      immutable tw = textWidth(tt);
      immutable x = rect.x + max(1, (rect.w - tw) / 2);
      c.pushClip(Rect(rect.x + 1, rect.y, rect.w - 2, 1));
      c.text(x, rect.y, tt, active ? t.title : t.frame);
      c.popClip();
    }
  }

  override void draw(Canvas c, Context ctx)
  {
    drawFrameAndTitle(c, ctx, isActive(ctx));
    c.pushClip(rect.inset(1));
    drawChildren(c, ctx);
    c.popClip();
  }
}

/// A modal dialog: content, a row of buttons, default/cancel handling and a
/// shadow.
final class Dialog : Pane
{
  Button defaultButton;
  bool escCancels = true;
  /// Set when the dialog has been closed; `result` holds the id of the button
  /// (or Id.cancel).
  bool done;
  int result = Id.none;
  private Box layout;
  private Box buttonRow;

  this(string title, Widget content = null)
  {
    super(title, null);
    padX = 2;
    padY = 1;
    layout = vbox(1);
    buttonRow = hbox(2);
    buttonRow.mainAlign = Align.center;
    if (content !is null)
      layout.add(content, 1);
    layout.add(buttonRow);
    setChild(layout);
    weightX = weightY = 0;
  }

  /// Set (or replace) the content above the buttons.
  void setContent(Widget w)
  {
    layout.kids = [w, buttonRow];
    w.parent = layout;
    layout.weightY = 0;
    w.weightY = max(w.weightY, 0);
  }

  /// Add a button that closes the dialog with its id. The first one added is
  /// the default.
  Button addButton(string label, int id, bool makeDefault = false,
    bool closes = true)
  {
    auto b = new Button(label, id, closes);
    buttonRow.add(b);
    if (makeDefault || defaultButton is null)
      setDefault(b);
    return b;
  }

  void setDefault(Button b)
  {
    if (defaultButton !is null)
      defaultButton.isDefault = false;
    defaultButton = b;
    b.isDefault = true;
  }

  override bool isActive(Context ctx)
  {
    return true;
  }

  override void draw(Canvas c, Context ctx)
  {
    auto t = ctx.theme;
    if (t.shadows)
    {
      c.restyle(Rect(rect.right, rect.y + 1, 2, rect.h), t.shadow);
      c.restyle(Rect(rect.x + 2, rect.bottom, rect.w, 1), t.shadow);
    }
    super.draw(c, ctx);
  }
}

/// Two children side by side (or stacked) with an adjustable seam; used for
/// tiling panes.
final class Split : Widget
{
  Widget a, b;
  bool sideBySide;
  double ratio;

  this(bool sideBySide, Widget a, Widget b, double ratio = 0.5)
  {
    this.sideBySide = sideBySide;
    this.a = a;
    this.b = b;
    this.ratio = ratio;
    a.parent = this;
    b.parent = this;
    weightX = weightY = 1;
  }

  override Size measure(Context ctx)
  {
    return Size(20, 6);
  }

  override Widget[] children()
  {
    return [a, b];
  }

  override void arrange(Rect r, Context ctx)
  {
    rect = r;
    immutable total = sideBySide ? r.w : r.h;
    immutable first = max(min(3, total), min(total - min(3, total),
        cast(int)(total * ratio + 0.5)));
    if (sideBySide)
    {
      a.arrange(Rect(r.x, r.y, first, r.h), ctx);
      b.arrange(Rect(r.x + first, r.y, r.w - first, r.h), ctx);
    }
    else
    {
      a.arrange(Rect(r.x, r.y, r.w, first), ctx);
      b.arrange(Rect(r.x, r.y + first, r.w, r.h - first), ctx);
    }
  }

  /// The two border cells at the seam belong to the splitter so it can be
  /// dragged.
  override Widget hit(Point p)
  {
    if (!visible || !rect.contains(p))
      return null;
    if (sideBySide ? (p.x == a.rect.right - 1 || p.x == b.rect.x) : (
        p.y == a.rect.bottom - 1 || p.y == b.rect.y))
      return this;
    return super.hit(p);
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    if (m.button != 0
        || (m.kind != MouseKind.press && m.kind != MouseKind.drag))
      return m.kind == MouseKind.release;
    if (sideBySide)
      ratio = double(m.x - rect.x) / max(1, rect.w);
    else
      ratio = double(m.y - rect.y) / max(1, rect.h);
    ratio = max(0.1, min(0.9, ratio));
    return true;
  }

  override void draw(Canvas c, Context ctx)
  {
    a.draw(c, ctx);
    b.draw(c, ctx);
  }
}
