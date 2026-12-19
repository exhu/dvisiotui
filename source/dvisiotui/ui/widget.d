/// Widget base class, UI context and text markup helpers.
module dvisiotui.ui.widget;

public import dvisiotui.geometry, dvisiotui.color, dvisiotui.screen,
  dvisiotui.theme.theme;
public import dvisiotui.input.keys, dvisiotui.input.events;
import std.uni : toLower;
import std.algorithm : max, min;

@safe:

/// Shared state handed to widgets while drawing and handling input.
final class Context
{
  Theme theme;
  EventQueue queue;
  Widget focused;
  /// Terminal cursor request made while drawing (focused text widgets).
  bool cursorVisible;
  Point cursor;
  /// Set when a widget asks for the modal dialog to close.
  bool closeRequested;
  int closeResult;
  /// Shared clipboard for text widgets.
  string clipboard;

  this(Theme t, EventQueue q)
  {
    theme = t;
    queue = q;
  }

  void focus(Widget w)
  {
    focused = w;
  }
  /// Post an `activated` event (pulled by the application).
  void activate(int id)
  {
    queue.post(Event.of(Event.Type.activated, id));
  }

  void closeDialog(int result)
  {
    closeRequested = true;
    closeResult = result;
  }

  bool isFocused(const Widget w) const
  {
    return focused is w;
  }

  void showCursor(int x, int y)
  {
    cursorVisible = true;
    cursor = Point(x, y);
  }
}

/// Parsed `"~O~K"` style text with a highlighted hotkey letter.
struct Markup
{
  string plain;
  dchar hot = 0; /// lower-cased hotkey character, 0 if none
  int hotCol = -1; /// column of hotkey in `plain`

  int width() const
  {
    return textWidth(plain);
  }
}

Markup parseMarkup(string s)
{
  Markup m;
  bool inHot = false;
  int col = 0;
  foreach (dchar c; s)
  {
    if (c == '~')
    {
      inHot = !inHot;
      continue;
    }
    if (inHot && m.hot == 0)
    {
      m.hot = toLower(c);
      m.hotCol = col;
    }
    m.plain ~= c;
    col += charWidth(c);
  }
  return m;
}

/// Draw markup text; returns width drawn.
int drawMarkup(Canvas c, int x, int y, const Markup m, Style normal, Style hot)
{
  int cx = x, col = 0;
  foreach (dchar ch; m.plain)
  {
    immutable w = charWidth(ch);
    c.put(cx, y, ch, col == m.hotCol ? hot : normal);
    if (w == 2)
      c.put(cx + 1, y, '\0', normal);
    cx += w;
    col += w;
  }
  return cx - x;
}

abstract class Widget
{
  Widget parent;
  Rect rect; /// absolute screen rectangle, set by arrange()
  bool visible = true;
  bool enabled = true;
  int weightX, weightY; /// share of extra space (0 = keep preferred size)
  bool stretch = true; /// fill the cross axis of the parent box
  int id; /// reported in `activated` events

  /// Preferred size.
  abstract Size measure(Context ctx);
  void arrange(Rect r, Context ctx)
  {
    rect = r;
  }

  abstract void draw(Canvas c, Context ctx);

  bool focusable() const
  {
    return false;
  }
  /// Hotkey letter (lower-case) or 0.
  dchar hotkey() const
  {
    return 0;
  }

  bool hotkeyMatches(dchar lc) const
  {
    return hotkey() != 0 && hotkey() == lc;
  }
  /// Called when Alt+hotkey is pressed.
  void hotActivate(Context ctx, dchar lc)
  {
    if (focusable())
      ctx.focus(this);
  }

  /// Key handling while focused. Return true if consumed.
  bool handle(Context ctx, ref Event e)
  {
    return false;
  }
  /// Mouse handling (press on this widget, or any event while captured).
  bool handleMouse(Context ctx, ref MouseEvent m)
  {
    return false;
  }

  Widget[] children()
  {
    return null;
  }

  Widget hit(Point p)
  {
    if (!visible || !rect.contains(p))
      return null;
    foreach_reverse (c; children())
      if (auto h = c.hit(p))
        return h;
    return this;
  }

  void collect(ref Widget[] o)
  {
    if (!visible || !enabled)
      return;
    o ~= this;
    foreach (c; children())
      c.collect(o);
  }

  /// Collect this widget and all visible, enabled descendants (tree order).
  final void collectInto(ref Widget[] o)
  {
    collect(o);
  }

  bool isAncestorOf(Widget w)
  {
    for (Widget p = w; p !is null; p = p.parent)
      if (p is this)
        return true;
    return false;
  }

  protected void drawChildren(Canvas c, Context ctx)
  {
    foreach (ch; children())
      if (ch.visible)
        ch.draw(c, ctx);
  }
}

/// A widget that simply draws children (base for containers).
abstract class Container : Widget
{
  protected Widget[] kids;
  override Widget[] children()
  {
    return kids;
  }

  T add(T : Widget)(T w)
  {
    kids ~= w;
    w.parent = this;
    return w;
  }

  override void draw(Canvas c, Context ctx)
  {
    drawChildren(c, ctx);
  }
}

unittest
{
  auto m = parseMarkup("~O~K now");
  assert(m.plain == "OK now" && m.hot == 'o' && m.hotCol == 0);
  auto m2 = parseMarkup("Save ~a~s");
  assert(m2.plain == "Save as" && m2.hot == 'a' && m2.hotCol == 5);
}
