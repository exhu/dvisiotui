/// Application: backend, event loop, drawing and modal helpers.
module dvisiotui.app;

import dvisiotui.backend;
import dvisiotui.geometry, dvisiotui.screen, dvisiotui.color;
import dvisiotui.input.keys, dvisiotui.input.events;
import dvisiotui.theme.theme, dvisiotui.theme.builtin;
import dvisiotui.ui.widget, dvisiotui.ui.desktop,
  dvisiotui.ui.pane, dvisiotui.ui.layout;
import dvisiotui.ui.widgets.basic, dvisiotui.ui.widgets.textinput,
  dvisiotui.ui.widgets.menubar;
import dvisiotui.model.models;
import core.time : MonoTime, msecs;
import std.conv : to;

@safe:

final class App
{
  Backend backend;
  Canvas canvas;
  Flusher flusher;
  InputParser parser;
  EventQueue queue;
  Context ctx;
  Desktop desktop;
  private bool open_;
  private MonoTime lastPress;
  private Point lastPressPos = Point(-1, -1);
  private bool quitting;

  /// Create an application on the real terminal (or a custom backend, e.g.
  /// TestBackend).
  this(Backend be = null, Theme theme = turboVision())
  {
    backend = be !is null ? be : new AnsiBackend;
    queue = new EventQueue;
    ctx = new Context(theme, queue);
    desktop = new Desktop;
    flusher = new Flusher;
    flusher.trueColor = AnsiBackend.trueColorSupported();
    auto s = backend.size();
    canvas = new Canvas(s.w, s.h);
    backend.enter();
    open_ = true;
  }

  /// Restore the terminal. Call (e.g. with scope(exit)) before the program
  /// ends.
  void close()
  {
    if (!open_)
      return;
    open_ = false;
    backend.leave();
  }

  @property Theme theme()
  {
    return ctx.theme;
  }

  @property void theme(Theme t)
  {
    ctx.theme = t;
    flusher.invalidate();
  }

  Size screenSize() const
  {
    return Size(canvas.width, canvas.height);
  }

  /// Post an event into the queue (e.g. a custom timer).
  void post(Event e)
  {
    queue.post(e);
  }

  /// Show a non-blocking modal dialog; its closing is reported as
  /// `dialogClosed` event.
  void show(Dialog d)
  {
    desktop.show(d, ctx);
  }

  /// Close the current modal dialog from application code.
  void closeDialog(int result)
  {
    ctx.closeDialog(result);
    immutable r = desktop.takeClose(ctx);
    if (r >= 0)
      queue.post(Event.of(Event.Type.dialogClosed, r));
  }

  /// Lay out and render the current state.
  void draw()
  {
    ctx.cursorVisible = false;
    desktop.arrange(Rect(0, 0, canvas.width, canvas.height), ctx);
    desktop.arrange(Rect(0, 0, canvas.width, canvas.height), ctx);
    canvas.fill(Rect(0, 0, canvas.width, canvas.height), ' ', Style.init);
    desktop.draw(canvas, ctx);
    auto out_ = flusher.flush(canvas);
    if (ctx.cursorVisible)
      out_ ~= "\x1b[" ~ (ctx.cursor.y + 1)
        .to!string ~ ";" ~ (ctx.cursor.x + 1).to!string ~ "H\x1b[?25h";
    else
      out_ ~= "\x1b[?25l";
    backend.write(out_);
  }

  /// Pull the next event. Returns false when the application should quit.
  /// `timeoutMs` < 0 blocks; otherwise a `timer` event is returned when it
  /// elapses.
  bool poll(out Event ev, int timeoutMs = -1)
  {
    if (quitting)
      return false;
    for (;;)
    {
      if (!queue.empty)
      {
        ev = queue.pop();
        process(ev);
        if (ev.type == Event.Type.quit)
        {
          quitting = true;
          return false;
        }
        return true;
      }
      draw();
      if (backend.quitRequested())
      {
        queue.post(Event.of(Event.Type.quit));
        continue;
      }
      const data = backend.read(parser.pending ? 25 : timeoutMs);
      if (backend.takeResize())
      {
        auto s = backend.size();
        canvas.resize(s.w, s.h);
        flusher.invalidate();
        queue.post(Event.ofResize(s));
      }
      if (data.length)
      {
        foreach (e; parser.feed(data))
          queue.post(e);
      }
      else if (parser.pending)
      {
        foreach (e; parser.flushPending())
          queue.post(e);
      }
      else if (timeoutMs >= 0 && queue.empty)
      {
        ev = Event.of(Event.Type.timer);
        return true;
      }
    }
  }

  private void process(ref Event ev)
  {
    if (ev.type == Event.Type.mouse && ev.mouse.kind == MouseKind.press)
    {
      immutable now = MonoTime.currTime;
      if (lastPressPos == Point(ev.mouse.x, ev.mouse.y) && now - lastPress < 400
          .msecs)
      {
        ev.mouse.clicks = 2;
        lastPress = MonoTime.zero;
      }
      else
        lastPress = now;
      lastPressPos = Point(ev.mouse.x, ev.mouse.y);
    }
    desktop.dispatch(ctx, ev);
    immutable r = desktop.takeClose(ctx);
    if (r >= 0)
      queue.post(Event.of(Event.Type.dialogClosed, r));
    // Ctrl-C that no widget used (e.g. as copy) quits
    if (ev.type == Event.Type.key && !ev.handled
        && ev.key.isChar('c', Mod.ctrl))
      ev.type = Event.Type.quit;
  }

  /// Run a dialog modally in a nested loop; returns the id of the button
  /// pressed (Id.cancel on Esc/quit).
  int runModal(Dialog d)
  {
    show(d);
    Event ev;
    while (!d.done)
    {
      if (!poll(ev, -1))
      {
        queue.post(Event.of(Event.Type.quit));
        quitting = false;
        return Id.cancel;
      }
    }
    return d.result;
  }

  /// Message box with buttons ("~O~K", ...); returns the id of the chosen
  /// button (1-based index unless `ids` given).
  int messageBox(string title, string text,
      const string[] buttons = ["~O~K"], const int[] ids = null)
  {
    auto d = new Dialog(title, new Label(text));
    foreach (i, b; buttons)
      d.addButton(b, ids.length > i ? ids[i] : cast(int)(i + 1));
    return runModal(d);
  }

  /// Prompt for a line of text; returns true if confirmed. `value` is updated
  /// on OK.
  bool inputBox(string title, string prompt, ref string value)
  {
    auto model = new TextModel(value);
    auto input = new TextInput(model);
    input.prefWidth = 40;
    auto body_ = vbox(0);
    body_.add(new Label(prompt, input));
    body_.add(input);
    auto d = new Dialog(title, body_);
    d.addButton("~O~K", Id.ok, true);
    d.addButton("~C~ancel", Id.cancel);
    if (runModal(d) != Id.ok)
      return false;
    value = model.text;
    return true;
  }
}
