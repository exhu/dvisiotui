/// Multi-line text editor widget bound to a TextModel.
module dvisiotui.ui.widgets.textarea;

import dvisiotui.ui.widget;
import dvisiotui.model.models;
import dvisiotui.ui.widgets.scrollbar;
import std.algorithm : max, min;
import std.array : join;
import std.conv : to;
import std.string : indexOf, splitLines, toLower;

@safe:

final class TextArea : Widget
{
  TextModel model;
  bool readOnly;
  private dstring[] lines = [""d];
  private uint seen = uint.max;
  private int row, col, arow, acol, top, left, wantCol;
  private bool dragBar;

  this(TextModel m = null)
  {
    model = m !is null ? m : new TextModel;
    weightX = 1;
    weightY = 1;
  }

  override bool focusable() const
  {
    return enabled;
  }

  override Size measure(Context ctx)
  {
    return Size(40, 10);
  }

  /// Cursor position (0-based).
  @property int cursorRow()
  {
    sync();
    return row;
  }

  @property int cursorCol()
  {
    sync();
    return col;
  }

  @property int lineCount()
  {
    sync();
    return cast(int) lines.length;
  }

  private int viewW() const
  {
    return max(1, rect.w - 1);
  }

  private int viewH() const
  {
    return max(1, rect.h);
  }

  private void sync()
  {
    if (model.version_ == seen)
      return;
    lines = null;
    foreach (l; model.text.splitLines())
      lines ~= l.to!dstring;
    if (model.text.length == 0 || model.text[$ - 1] == '\n')
      lines ~= ""d;
    if (lines.length == 0)
      lines = [""d];
    row = min(row, cast(int) lines.length - 1);
    col = min(col, cast(int) lines[row].length);
    arow = row;
    acol = col;
    top = min(top, max(0, cast(int) lines.length - 1));
    seen = model.version_;
  }

  private void commit()
  {
    string s;
    foreach (i, l; lines)
    {
      if (i)
        s ~= '\n';
      s ~= l.to!string;
    }
    model.text = s;
    seen = model.version_;
  }

  /// Move cursor to line (0-based) and scroll it into view.
  void gotoLine(int line)
  {
    sync();
    row = max(0, min(line, cast(int) lines.length - 1));
    col = 0;
    arow = row;
    acol = col;
    ensureVisible();
  }

  /// Search forward from the cursor (wrapping); selects the match. Case-
  /// insensitive.
  bool find(string needle)
  {
    sync();
    if (needle.length == 0)
      return false;
    auto nd = needle.toLower().to!dstring;
    foreach (k; 0 .. cast(int) lines.length + 1)
    {
      immutable r = (row + k) % cast(int) lines.length;
      auto ln = lines[r].to!string.toLower().to!dstring;
      immutable from = (k == 0) ? min(col, cast(int) ln.length) : 0;
      immutable at = ln[from .. $].indexOf(nd);
      if (at >= 0)
      {
        row = r;
        arow = r;
        acol = from + cast(int) at;
        col = acol + cast(int) nd.length;
        ensureVisible();
        return true;
      }
    }
    return false;
  }

  private bool hasSel() const
  {
    return row != arow || col != acol;
  }

  private void ordered(out int r0, out int c0, out int r1, out int c1) const
  {
    if (arow < row || (arow == row && acol <= col))
    {
      r0 = arow;
      c0 = acol;
      r1 = row;
      c1 = col;
    }
    else
    {
      r0 = row;
      c0 = col;
      r1 = arow;
      c1 = acol;
    }
  }

  private dstring selectedText()
  {
    int r0, c0, r1, c1;
    ordered(r0, c0, r1, c1);
    if (r0 == r1)
      return lines[r0][c0 .. c1];
    dstring s = lines[r0][c0 .. $];
    foreach (r; r0 + 1 .. r1)
      s ~= "\n"d ~ lines[r];
    return s ~ "\n"d ~ lines[r1][0 .. c1];
  }

  private void deleteSel()
  {
    int r0, c0, r1, c1;
    ordered(r0, c0, r1, c1);
    lines = lines[0 .. r0] ~ [lines[r0][0 .. c0] ~ lines[r1][c1 .. $]]
      ~ lines[r1 + 1 .. $];
    row = arow = r0;
    col = acol = c0;
    wantCol = col;
  }

  private void insert(dstring s)
  {
    if (readOnly)
      return;
    if (hasSel)
      deleteSel();
    auto parts = splitLinesKeep(s.to!string);
    auto tail = lines[row][col .. $];
    if (parts.length == 1)
    {
      lines[row] = lines[row][0 .. col] ~ parts[0] ~ tail;
      col += cast(int) parts[0].length;
    }
    else
    {
      auto head = lines[row][0 .. col] ~ parts[0];
      dstring[] mid;
      foreach (p; parts[1 .. $ - 1])
        mid ~= p;
      lines = lines[0 .. row] ~ [head] ~ mid ~ [parts[$ - 1] ~ tail]
        ~ lines[row + 1 .. $];
      row += cast(int) parts.length - 1;
      col = cast(int) parts[$ - 1].length;
    }
    arow = row;
    acol = col;
    wantCol = col;
    commit();
  }

  private static dstring[] splitLinesKeep(string s)
  {
    dstring[] r;
    foreach (l; s.split3())
      r ~= l.to!dstring;
    return r;
  }

  private void ensureVisible()
  {
    if (row < top)
      top = row;
    if (row >= top + viewH)
      top = row - viewH + 1;
    if (col < left)
      left = col;
    if (col >= left + viewW)
      left = col - viewW + 1;
    top = max(0, top);
    left = max(0, left);
  }

  private void moveTo(int r, int c, bool extend, bool keepWant = false)
  {
    row = max(0, min(r, cast(int) lines.length - 1));
    col = max(0, min(c, cast(int) lines[row].length));
    if (!keepWant)
      wantCol = col;
    if (!extend)
    {
      arow = row;
      acol = col;
    }
    ensureVisible();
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
    case Key.up:
      moveTo(row - 1, wantCol, ext, true);
      return true;
    case Key.down:
      moveTo(row + 1, wantCol, ext, true);
      return true;
    case Key.left:
      if (col > 0)
        moveTo(row, col - 1, ext);
      else if (row > 0)
        moveTo(row - 1, cast(int) lines[row - 1].length, ext);
      return true;
    case Key.right:
      if (col < lines[row].length)
        moveTo(row, col + 1, ext);
      else if (row + 1 < lines.length)
        moveTo(row + 1, 0, ext);
      return true;
    case Key.home:
      if (k.ctrl)
        moveTo(0, 0, ext);
      else
        moveTo(row, 0, ext);
      return true;
    case Key.end:
      if (k.ctrl)
        moveTo(cast(int) lines.length - 1, int.max, ext);
      else
        moveTo(row, int.max, ext);
      return true;
    case Key.pageUp:
      moveTo(row - viewH + 1, wantCol, ext, true);
      top = max(0, top - viewH + 1);
      return true;
    case Key.pageDown:
      moveTo(row + viewH - 1, wantCol, ext, true);
      return true;
    case Key.enter:
      if (readOnly)
        return true;
      {
        int ind = 0;
        while (ind < lines[row].length && lines[row][ind] == ' ' && ind < col)
          ind++;
        dstring indent = "\n"d;
        foreach (_; 0 .. min(ind, 64))
          indent ~= ' ';
        insert(indent);
      }
      ensureVisible();
      return true;
    case Key.tab:
      insert("    "d[0 .. 4 - col % 4]);
      ensureVisible();
      return true;
    case Key.backspace:
      if (readOnly)
        return true;
      if (hasSel)
        deleteSel();
      else if (col > 0)
      {
        lines[row] = lines[row][0 .. col - 1] ~ lines[row][col .. $];
        col--;
        acol = col;
        wantCol = col;
      }
      else if (row > 0)
      {
        immutable pl = cast(int) lines[row - 1].length;
        lines = lines[0 .. row - 1] ~ [lines[row - 1] ~ lines[row]]
          ~ lines[row + 1 .. $];
        row--;
        col = pl;
        arow = row;
        acol = col;
        wantCol = col;
      }
      commit();
      ensureVisible();
      return true;
    case Key.del:
      if (readOnly)
        return true;
      if (hasSel)
        deleteSel();
      else if (col < lines[row].length)
        lines[row] = lines[row][0 .. col] ~ lines[row][col + 1 .. $];
      else if (row + 1 < lines.length)
        lines = lines[0 .. row] ~ [lines[row] ~ lines[row + 1]]
          ~ lines[row + 2 .. $];
      commit();
      return true;
    case Key.character:
      if (k.ctrl && !k.alt)
      {
        switch (k.ch)
        {
        case 'a':
          arow = 0;
          acol = 0;
          row = cast(int) lines.length - 1;
          col = cast(int) lines[row].length;
          return true;
        case 'c':
          if (!hasSel)
            return false;
          ctx.clipboard = selectedText().to!string;
          return true;
        case 'x':
          if (!hasSel)
            return false;
          ctx.clipboard = selectedText().to!string;
          if (!readOnly)
          {
            deleteSel();
            commit();
          }
          return true;
        case 'v':
          insert(ctx.clipboard.to!dstring);
          ensureVisible();
          return true;
        case 'k':
          if (readOnly)
            return true;
          arow = row;
          acol = 0;
          col = cast(int) lines[row].length;
          deleteSel();
          if (lines.length > 1)
            lines = lines[0 .. row] ~ lines[row + 1 .. $];
          row = min(row, cast(int) lines.length - 1);
          col = acol = 0;
          arow = row;
          commit();
          return true;
        default:
          return false;
        }
      }
      if (k.printable)
      {
        insert([k.ch].idup);
        ensureVisible();
        return true;
      }
      return false;
    default:
      return false;
    }
  }

  private void place(int mx, int my, bool extend)
  {
    moveTo(top + (my - rect.y), left + (mx - rect.x), extend);
  }

  override bool handleMouse(Context ctx, ref MouseEvent m)
  {
    sync();
    if (m.kind == MouseKind.wheelUp)
    {
      top = max(0, top - 3);
      return true;
    }
    if (m.kind == MouseKind.wheelDown)
    {
      top = max(0, min(top + 3, cast(int) lines.length - 1));
      return true;
    }
    if (m.button != 0)
      return false;
    immutable onBar = m.x == rect.right - 1;
    if (m.kind == MouseKind.press)
    {
      dragBar = onBar;
      if (onBar)
        top = vscrollClick(rect.y, rect.h, m.y,
            cast(int) lines.length, viewH, top, false);
      else
        place(m.x, m.y, (m.mods & Mod.shift) != 0);
      return true;
    }
    if (m.kind == MouseKind.drag)
    {
      if (dragBar)
        top = vscrollClick(rect.y, rect.h, m.y, cast(int) lines.length,
            viewH, top, true);
      else
      {
        immutable y = min(max(m.y, rect.y), rect.bottom - 1);
        place(min(m.x, rect.right - 2), y, true);
      }
      return true;
    }
    return m.kind == MouseKind.release;
  }

  override void draw(Canvas c, Context ctx)
  {
    sync();
    auto t = ctx.theme;
    immutable focused = ctx.isFocused(this);
    auto base = !enabled ? t.disabled : t.input;
    top = max(0, min(top, cast(int) lines.length - 1));
    int r0, c0, r1, c1;
    ordered(r0, c0, r1, c1);
    immutable sel = hasSel;
    foreach (ry; 0 .. rect.h)
    {
      immutable ln = top + ry;
      immutable y = rect.y + ry;
      c.fill(Rect(rect.x, y, viewW, 1), ' ', base);
      if (ln >= lines.length)
        continue;
      auto s = lines[ln];
      foreach (cx; 0 .. viewW)
      {
        immutable idx = left + cx;
        immutable inSel = sel && (ln > r0 || (ln == r0 && idx >= c0))
          && (ln < r1 || (ln == r1 && idx < c1));
        immutable ch = idx < s.length ? (s[idx] == '\t' ? ' ' : s[idx]) : ' ';
        if (idx < s.length || inSel)
          c.put(rect.x + cx, y, ch, inSel ? t.inputSelection : base);
      }
    }
    drawVScroll(c, ctx, rect.right - 1, rect.y, rect.h, top,
        cast(int) lines.length, viewH);
    if (focused && row >= top && row < top + rect.h && col >= left
        && col < left + viewW)
      ctx.showCursor(rect.x + col - left, rect.y + row - top);
  }
}

private string[] split3(string s) @safe
{
  string[] r;
  size_t st = 0;
  foreach (i, ch; s)
    if (ch == '\n')
    {
      r ~= s[st .. i];
      st = i + 1;
    }
  r ~= s[st .. $];
  return r;
}
