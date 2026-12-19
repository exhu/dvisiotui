/// Versioned models: widgets read and write them; applications pull by
/// comparing `version_`.
module dvisiotui.model.models;

import std.algorithm : min, max;

@safe:

/// Base class: every mutation bumps `version_`.
class Model
{
  private uint ver;
  /// Monotonic change counter. Compare with a remembered value to detect
  /// changes.
  final @property uint version_() const
  {
    return ver;
  }

  protected final void bump()
  {
    ver++;
  }
}

/// Helper to detect changes in a model since the last query.
struct Watch(M : Model)
{
  M model;
  private uint seen = uint.max;
  this(M m)
  {
    model = m;
  }
  /// True (once) if the model changed since the previous call (also true on
  /// first call).
  bool changed()
  {
    if (seen == model.version_)
      return false;
    seen = model.version_;
    return true;
  }
}

Watch!M watch(M : Model)(M m)
{
  return Watch!M(m);
}

final class TextModel : Model
{
  private string txt;
  this(string t = "")
  {
    txt = t;
  }

  @property string text() const
  {
    return txt;
  }

  @property void text(string t)
  {
    if (t != txt)
    {
      txt = t;
      bump();
    }
  }
}

final class BoolModel : Model
{
  private bool v;
  this(bool b = false)
  {
    v = b;
  }

  @property bool value() const
  {
    return v;
  }

  @property void value(bool b)
  {
    if (b != v)
    {
      v = b;
      bump();
    }
  }

  void toggle()
  {
    v = !v;
    bump();
  }
}

/// Selected index among alternatives (radio groups, combo-like choices).
final class ChoiceModel : Model
{
  private int sel;
  this(int s = 0)
  {
    sel = s;
  }

  @property int selected() const
  {
    return sel;
  }

  @property void selected(int s)
  {
    if (s != sel)
    {
      sel = s;
      bump();
    }
  }
}

/// A list of strings with selection and scroll position (list boxes).
final class ListModel : Model
{
  private string[] its;
  private int sel;
  private int topIdx;
  this(string[] items = null)
  {
    its = items.dup;
  }

  @property const(string)[] items() const
  {
    return its;
  }

  @property void items(string[] i)
  {
    its = i.dup;
    sel = min(sel, cast(int) its.length - 1);
    if (sel < 0)
      sel = 0;
    topIdx = 0;
    bump();
  }

  @property int length() const
  {
    return cast(int) its.length;
  }

  @property int selected() const
  {
    return sel;
  }

  @property void selected(int s)
  {
    s = max(0, min(s, cast(int) its.length - 1));
    if (s != sel)
    {
      sel = s;
      bump();
    }
  }

  @property int top() const
  {
    return topIdx;
  }

  @property void top(int t)
  {
    if (t != topIdx)
    {
      topIdx = t;
      bump();
    }
  }
  /// Selected item text, or "" if empty.
  @property string current() const
  {
    return its.length ? its[sel] : "";
  }

  void add(string s)
  {
    its ~= s;
    bump();
  }

  void clear()
  {
    its = null;
    sel = 0;
    topIdx = 0;
    bump();
  }
}

/// Progress 0..1 with an optional label.
final class ProgressModel : Model
{
  private double v;
  private string lbl;
  @property double value() const
  {
    return v;
  }

  @property void value(double x)
  {
    x = max(0.0, min(1.0, x));
    if (x != v)
    {
      v = x;
      bump();
    }
  }

  @property string label() const
  {
    return lbl;
  }

  @property void label(string l)
  {
    if (l != lbl)
    {
      lbl = l;
      bump();
    }
  }
}

/// Counts activations of a button; pull `count` to see how often it was
/// pressed.
final class ActionModel : Model
{
  private int cnt;
  @property int count() const
  {
    return cnt;
  }

  void trigger()
  {
    cnt++;
    bump();
  }
}

unittest
{
  auto m = new BoolModel;
  auto w = watch(m);
  assert(w.changed());
  assert(!w.changed());
  m.toggle();
  assert(w.changed() && m.value);
  m.value = true; // no change
  assert(!w.changed());
  auto l = new ListModel(["a", "b"]);
  l.selected = 5;
  assert(l.selected == 1 && l.current == "b");
}
