/// Event type, input parser and event queue.
module dvisiotui.input.events;

import dvisiotui.input.keys;
import dvisiotui.geometry;
import std.conv : to;
import std.utf : decode;

@safe:

struct Event
{
  enum Type : ubyte
  {
    none,
    key, /// key press
    mouse, /// mouse press/release/drag/wheel
    resize, /// terminal resized: `size`
    timer, /// poll() timeout elapsed (or posted timer)
    /// a widget (button, list item, menu item...) was activated: `id`
    activated,
    dialogClosed, /// modal dialog closed: `id` is its result code
    quit, /// request to terminate (Ctrl-C or window hangup)
  }

  Type type;
  KeyEvent key;
  MouseEvent mouse;
  Size size;
  int id;
  bool handled; /// set when the library already acted on this event

  static Event ofKey(KeyEvent k)
  {
    Event e;
    e.type = Type.key;
    e.key = k;
    return e;
  }

  static Event ofMouse(MouseEvent m)
  {
    Event e;
    e.type = Type.mouse;
    e.mouse = m;
    return e;
  }

  static Event ofResize(Size s)
  {
    Event e;
    e.type = Type.resize;
    e.size = s;
    return e;
  }

  static Event of(Type t, int id = 0)
  {
    Event e;
    e.type = t;
    e.id = id;
    return e;
  }
}

/// FIFO of pending events.
final class EventQueue
{
  private Event[] items;
  private size_t head;

  void post(Event e) @safe
  {
    items ~= e;
  }

  bool empty() const @safe
  {
    return head >= items.length;
  }

  Event pop() @safe
  {
    auto e = items[head++];
    if (head == items.length)
    {
      items.length = 0;
      head = 0;
    }
    return e;
  }

  size_t length() const @safe
  {
    return items.length - head;
  }
}

/// Incremental parser turning terminal bytes into events (keys, SGR mouse,
/// bracketed paste ignored).
struct InputParser
{
  private ubyte[] buf;

  /// Feed bytes; returns completed events. A trailing lone ESC is kept until
  /// `flushPending`.
  Event[] feed(const(ubyte)[] data) @safe
  {
    buf ~= data;
    Event[] outp;
    while (buf.length)
    {
      Event e;
      immutable n = parseOne(e);
      if (n == 0)
        break; // incomplete
      buf = buf[n .. $];
      if (e.type != Event.Type.none)
        outp ~= e;
    }
    return outp;
  }

  /// Called after an input timeout: an incomplete sequence beginning with ESC
  /// is a plain Escape key.
  Event[] flushPending() @safe
  {
    Event[] outp;
    if (buf.length && buf[0] == 27)
    {
      outp ~= Event.ofKey(KeyEvent(Key.escape, 0, 0));
      buf = buf[1 .. $];
      outp ~= feed(null);
    }
    buf.length = 0;
    return outp;
  }

  bool pending() const @safe
  {
    return buf.length != 0;
  }

  private int parseOne(out Event e) @safe
  {
    immutable b = buf[0];
    if (b == 27)
      return parseEsc(e);
    return parseChar(e, 0);
  }

  private int parseChar(out Event e, ubyte mods, int off = 0) @safe
  {
    immutable b = buf[off];
    if (b < 0x80)
    {
      e = Event.ofKey(ctrlKey(b, mods));
      return off + 1;
    }
    // UTF-8
    int len = b >= 0xF0 ? 4 : b >= 0xE0 ? 3 : b >= 0xC0 ? 2 : 1;
    if (buf.length < off + len)
      return 0;
    dchar c = '?';
    try
    {
      size_t i = 0;
      auto s = cast(string) buf[off .. off + len].idup;
      c = decode(s, i);
    }
    catch (Exception)
    {
    }
    e = Event.ofKey(KeyEvent(Key.character, c, mods));
    return off + len;
  }

  private static KeyEvent ctrlKey(ubyte b, ubyte mods) @safe pure nothrow @nogc
  {
    switch (b)
    {
    case 9:
      return KeyEvent(Key.tab, 0, mods);
    case 10:
    case 13:
      return KeyEvent(Key.enter, 0, mods);
    case 8:
    case 127:
      return KeyEvent(Key.backspace, 0, mods);
    case 0:
      return KeyEvent(Key.character, ' ', mods | Mod.ctrl);
    default:
      break;
    }
    if (b < 32)
      return KeyEvent(Key.character, cast(dchar)('a' + b - 1), mods | Mod.ctrl);
    return KeyEvent(Key.character, b, mods);
  }

  private int parseEsc(out Event e) @safe
  {
    if (buf.length < 2)
      return 0;
    immutable b1 = buf[1];
    if (b1 == '[')
      return parseCsi(e);
    if (b1 == 'O')
    {
      if (buf.length < 3)
        return 0;
      Key k = Key.none;
      switch (buf[2])
      {
      case 'P':
        k = Key.f1;
        break;
      case 'Q':
        k = Key.f2;
        break;
      case 'R':
        k = Key.f3;
        break;
      case 'S':
        k = Key.f4;
        break;
      case 'A':
        k = Key.up;
        break;
      case 'B':
        k = Key.down;
        break;
      case 'C':
        k = Key.right;
        break;
      case 'D':
        k = Key.left;
        break;
      case 'H':
        k = Key.home;
        break;
      case 'F':
        k = Key.end;
        break;
      default:
        break;
      }
      if (k != Key.none)
        e = Event.ofKey(KeyEvent(k, 0, 0));
      return 3;
    }
    if (b1 == 27)
    { // ESC ESC: treat first as Escape key
      e = Event.ofKey(KeyEvent(Key.escape, 0, 0));
      return 1;
    }
    // Alt + char
    return parseChar(e, Mod.alt, 1);
  }

  private int parseCsi(out Event e) @safe
  {
    size_t i = 2;
    while (i < buf.length && buf[i] >= 0x20 && buf[i] <= 0x3F)
      i++;
    if (i >= buf.length)
      return 0;
    immutable fin = buf[i];
    auto params = cast(string) buf[2 .. i].idup;
    immutable consumed = cast(int)(i + 1);
    if (params.length && params[0] == '<' && (fin == 'M' || fin == 'm'))
    {
      e = parseSgrMouse(params[1 .. $], fin == 'm');
      return consumed;
    }
    int[] nums;
    {
      int cur = -1;
      foreach (ch; params)
      {
        if (ch >= '0' && ch <= '9')
          cur = (cur < 0 ? 0 : cur) * 10 + (ch - '0');
        else if (ch == ';')
        {
          nums ~= cur < 0 ? 0 : cur;
          cur = -1;
        }
      }
      nums ~= cur < 0 ? 0 : cur;
    }
    ubyte mods = 0;
    if (nums.length >= 2 && nums[1] > 1)
      mods = cast(ubyte)((nums[1] - 1) & 7);
    Key k = Key.none;
    switch (fin)
    {
    case 'A':
      k = Key.up;
      break;
    case 'B':
      k = Key.down;
      break;
    case 'C':
      k = Key.right;
      break;
    case 'D':
      k = Key.left;
      break;
    case 'H':
      k = Key.home;
      break;
    case 'F':
      k = Key.end;
      break;
    case 'Z':
      k = Key.backtab;
      mods |= Mod.shift;
      break;
    case 'P':
      k = Key.f1;
      break;
    case 'Q':
      k = Key.f2;
      break;
    case 'S':
      k = Key.f4;
      break;
    case '~':
      switch (nums[0])
      {
      case 1:
      case 7:
        k = Key.home;
        break;
      case 2:
        k = Key.insert;
        break;
      case 3:
        k = Key.del;
        break;
      case 4:
      case 8:
        k = Key.end;
        break;
      case 5:
        k = Key.pageUp;
        break;
      case 6:
        k = Key.pageDown;
        break;
      case 11:
        k = Key.f1;
        break;
      case 12:
        k = Key.f2;
        break;
      case 13:
        k = Key.f3;
        break;
      case 14:
        k = Key.f4;
        break;
      case 15:
        k = Key.f5;
        break;
      case 17:
        k = Key.f6;
        break;
      case 18:
        k = Key.f7;
        break;
      case 19:
        k = Key.f8;
        break;
      case 20:
        k = Key.f9;
        break;
      case 21:
        k = Key.f10;
        break;
      case 23:
        k = Key.f11;
        break;
      case 24:
        k = Key.f12;
        break;
      default:
        break;
      }
      break;
    default:
      break;
    }
    if (k != Key.none)
      e = Event.ofKey(KeyEvent(k, 0, mods));
    return consumed;
  }

  private static Event parseSgrMouse(string p, bool release) @safe
  {
    int[3] v;
    int idx = 0;
    foreach (ch; p)
    {
      if (ch == ';')
      {
        if (++idx > 2)
          break;
      }
      else if (ch >= '0' && ch <= '9')
        v[idx] = v[idx] * 10 + (ch - '0');
    }
    MouseEvent m;
    immutable cb = v[0];
    m.x = v[1] - 1;
    m.y = v[2] - 1;
    m.mods = cast(ubyte)(((cb & 4) ? Mod.shift : 0) | ((cb & 8)
        ? Mod.alt : 0) | ((cb & 16) ? Mod.ctrl : 0));
    if (cb & 64)
    {
      m.kind = (cb & 1) ? MouseKind.wheelDown : MouseKind.wheelUp;
    }
    else
    {
      m.button = cast(ubyte)(cb & 3);
      if (cb & 32)
        m.kind = (m.button == 3) ? MouseKind.move : MouseKind.drag;
      else
        m.kind = release ? MouseKind.release : MouseKind.press;
      if (m.button == 3)
        m.button = 0;
    }
    return Event.ofMouse(m);
  }
}

unittest
{
  InputParser p;
  auto ev = p.feed(cast(const(ubyte)[]) "a\x1b[A\x1b[1;5C\r\x03");
  assert(ev.length == 5);
  assert(ev[0].key.printable && ev[0].key.ch == 'a');
  assert(ev[1].key.key == Key.up);
  assert(ev[2].key.key == Key.right && ev[2].key.ctrl);
  assert(ev[3].key.key == Key.enter);
  assert(ev[4].key.isChar('c', Mod.ctrl));
  // partial escape
  assert(p.feed(cast(const(ubyte)[]) "\x1b").length == 0);
  auto f = p.flushPending();
  assert(f.length == 1 && f[0].key.key == Key.escape);
  // alt + char, F-keys, utf-8
  ev = p.feed(cast(const(ubyte)[]) "\x1bx\x1b[15~\x1bOQ\xc3\xa9");
  assert(ev.length == 4 && ev[0].key.alt && ev[0].key.ch == 'x');
  assert(ev[1].key.key == Key.f5 && ev[2].key.key == Key.f2
      && ev[3].key.ch == 'é');
  // split sequence
  assert(p.feed(cast(const(ubyte)[]) "\x1b[").length == 0);
  assert(p.feed(cast(const(ubyte)[]) "B").length == 1);
  // SGR mouse
  ev = p.feed(cast(const(
      ubyte)[]) "\x1b[<0;10;5M\x1b[<0;10;5m\x1b[<64;3;3M\x1b[<32;11;5M");
  assert(ev.length == 4);
  assert(ev[0].mouse.kind == MouseKind.press && ev[0].mouse.x == 9
      && ev[0].mouse.y == 4);
  assert(ev[1].mouse.kind == MouseKind.release);
  assert(ev[2].mouse.kind == MouseKind.wheelUp);
  assert(ev[3].mouse.kind == MouseKind.drag);
  auto q = new EventQueue;
  q.post(Event.of(Event.Type.timer));
  assert(!q.empty && q.pop().type == Event.Type.timer && q.empty);
}
