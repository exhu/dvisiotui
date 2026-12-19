/// Single-line text input bound to a TextModel.
module dvisiotui.ui.widgets.textinput;

import dvisiotui.ui.widget;
import dvisiotui.model.models;
import std.algorithm : max, min;
import std.conv : to;
import std.uni : isAlphaNum;

@safe:

final class TextInput : Widget
{
  TextModel model;
  bool password;
  int prefWidth = 20;
  int maxLength = int.max;
  private dstring buf;
  private uint seen = uint.max;
  private int cur, anchor, scroll;

  this(TextModel m = null)
  {
    model = m !is null ? m : new TextModel;
    weightX = 1;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override Size measure(Context ctx)
  {
    return Size(prefWidth, 1);
  }

  private void sync()
  {
    if (model.version_ != seen)
    {
      buf = model.text.to!dstring;
      cur = min(cur, cast(int) buf.length);
      if (seen == uint.max)
        cur = cast(int) buf.length;
      anchor = cur;
      seen = model.version_;
    }
  }

  private void commit()
  {
    model.text = buf.to!string;
    seen = model.version_;
  }

  private bool hasSel() const
  {
    return cur != anchor;
  }

  private int selLo() const
  {
    return min(cur, anchor);
  }

  private int selHi() const
  {
    return max(cur, anchor);
  }

  /// Select all text and put cursor at the end.
  void selectAll()
  {
    sync();
    anchor = 0;
    cur = cast(int) buf.length;
  }

  private void deleteSel()
  {
    buf = buf[0 .. selLo] ~ buf[selHi .. $];
    cur = anchor = selLo;
  }

  private void insert(dstring s)
  {
    if (hasSel)
      deleteSel();
    if (buf.length + s.length > maxLength)
      return;
    buf = buf[0 .. cur] ~ s ~ buf[cur .. $];
    cur += cast(int) s.length;
    anchor = cur;
    commit();
  }

  private void move(int to, bool extend)
  {
    cur = max(0, min(cast(int) buf.length, to));
    if (!extend)
      anchor = cur;
  }

  private int wordLeft()
  {
    int i = cur;
    while (i > 0 && !isAlphaNum(buf[i - 1]))
      i--;
    while (i > 0 && isAlphaNum(buf[i - 1]))
      i--;
    return i;
  }

  private int wordRight()
  {
    int i = cur;
    immutable n = cast(int) buf.length;
    while (i < n && !isAlphaNum(buf[i]))
      i++;
    while (i < n && isAlphaNum(buf[i]))
      i++;
    return i;
  }

  override bool handle(Context ctx, ref Event e)
  {
    if (e.type != Event.Type.key)
      return false;
    sync();
    auto k = e.key;
    immutable ext = k.shift;
    switch (k.key)
    {
    case Key.left:
      move(k.ctrl ? wordLeft() : (hasSel && !ext ? selLo : cur - 1), ext);
      return true;
    case Key.right:
      move(k.ctrl ? wordRight() : (hasSel && !ext ? selHi : cur + 1), ext);
      return true;
    case Key.home:
      move(0, ext);
      return true;
    case Key.end:
      move(cast(int) buf.length, ext);
      return true;
    case Key.backspace:
      if (hasSel)
        deleteSel();
      else if (cur > 0)
      {
        buf = buf[0 .. cur - 1] ~ buf[cur .. $];
        cur--;
        anchor = cur;
      }
      commit();
      return true;
    case Key.del:
      if (hasSel)
        deleteSel();
      else if (cur < buf.length)
        buf = buf[0 .. cur] ~ buf[cur + 1 .. $];
      commit();
      return true;
    case Key.character:
      if (k.ctrl && !k.alt)
      {
        switch (k.ch)
        {
        case 'a':
          selectAll();
          return true;
        case 'c':
          if (!hasSel)
            return false;
          ctx.clipboard = buf[selLo .. selHi].to!string;
          return true;
        case 'x':
          if (!hasSel)
            return false;
          ctx.clipboard = buf[selLo .. selHi].to!string;
          deleteSel();
          commit();
          return true;
        case 'v':
          insert(ctx.clipboard.to!dstring);
          return true;
        case 'u':
          buf = buf[cur .. $];
          cur = anchor = 0;
          commit();
          return true;
        default:
          return false;
        }
      }
      if (k.printable)
      {
        insert([k.ch].idup);
        return true;
      }
      return false;
    default:
      return false;
    }
  }

  private int indexAt(int mx)
  {
    return max(0, min(cast(int) buf.length, scroll + mx - rect.x));
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    sync();
    if (m.button != 0)
      return false;
    if (m.kind == MouseKind.press)
    {
      if (m.clicks >= 2)
      {
        selectAll();
        return true;
      }
      cur = indexAt(m.x);
      if (!m.mods)
        anchor = cur;
      else if ((m.mods & Mod.shift) == 0)
        anchor = cur;
      return true;
    }
    if (m.kind == MouseKind.drag)
    {
      cur = indexAt(m.x);
      return true;
    }
    return m.kind == MouseKind.release;
  }

  override void draw(Canvas c, Context ctx)
  {
    sync();
    auto t = ctx.theme;
    immutable focused = ctx.isFocused(this);
    immutable w = rect.w;
    if (cur < scroll)
      scroll = cur;
    if (cur >= scroll + w)
      scroll = cur - w + 1;
    scroll = max(0, scroll);
    auto base = !enabled ? t.disabled : focused ? t.inputFocus : t.input;
    c.fill(Rect(rect.x, rect.y, w, 1), ' ', base);
    foreach (i; 0 .. w)
    {
      immutable idx = scroll + i;
      if (idx >= buf.length)
        break;
      auto st = (hasSel && idx >= selLo && idx < selHi)
        ? t.inputSelection : base;
      c.put(rect.x + i, rect.y, password ? '*' : buf[idx], st);
    }
    if (focused)
      ctx.showCursor(rect.x + cur - scroll, rect.y);
  }
}
