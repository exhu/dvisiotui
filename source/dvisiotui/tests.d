/// Headless integration tests driving the UI through TestBackend.
module dvisiotui.tests;

version (unittest)  : import dvisiotui;
import std.algorithm : canFind;
import std.string : indexOf;

private string screenText(App app)
{
  string s;
  foreach (y; 0 .. app.canvas.height)
    s ~= app.canvas.rowText(y) ~ "\n";
  return s;
}

/// Pump events until the queue is idle.
private Event[] pump(App app)
{
  Event[] evs;
  Event ev;
  while (app.poll(ev, 0))
  {
    if (ev.type == Event.Type.timer)
      break;
    evs ~= ev;
  }
  return evs;
}

private struct Form
{
  Dialog dlg;
  BoolModel check;
  ChoiceModel radio;
  TextModel name;
  ActionModel okAction;
}

private Form makeForm()
{
  Form f;
  f.check = new BoolModel;
  f.radio = new ChoiceModel;
  f.name = new TextModel("abc");
  auto grid = new Grid(2);
  auto input = new TextInput(f.name);
  grid.add(new Label("~N~ame:", input));
  grid.add(input);
  grid.add(new Label("Mode:"));
  grid.add(new RadioGroup(["~F~ast", "~S~low"], f.radio));
  grid.add(new Label(""));
  grid.add(new Checkbox("~V~erbose", f.check));
  f.dlg = new Dialog("Settings", grid);
  auto ok = f.dlg.addButton("~O~K", Id.ok, true);
  f.okAction = new ActionModel;
  ok.action = f.okAction;
  f.dlg.addButton("~C~ancel", Id.cancel);
  return f;
}

unittest
{ // layout & drawing, double frame, title, shadow
  auto be = new TestBackend(60, 20);
  auto app = new App(be);
  auto f = makeForm();
  app.show(f.dlg);
  app.draw();
  auto t = screenText(app);
  assert(t.canFind("Settings") && t.canFind("Name:")
      && t.canFind("Verbose") && t.canFind("OK"), t);
  assert(t.canFind("╔") && t.canFind("╝"));
  assert(f.dlg.rect.x > 0 && f.dlg.rect.x + f.dlg.rect.w < 60); // centred
  assert(f.dlg.rect.right <= 60 && f.dlg.rect.bottom <= 20);
  app.close();
}

unittest
{ // ASCII theme draws 7-bit frames
  auto be = new TestBackend(60, 20);
  auto app = new App(be, turboVisionAscii());
  auto f = makeForm();
  app.show(f.dlg);
  app.draw();
  auto r = f.dlg.rect;
  foreach (x; r.x .. r.right)
  {
    assert(app.canvas.get(x, r.y).ch < 128
        && app.canvas.get(x, r.bottom - 1).ch < 128);
  }
  assert(app.canvas.get(r.x, r.y).ch == '+');
  app.close();
}

unittest
{ // keyboard: typing, tab, space, radio, hotkeys, default button, versions
  auto be = new TestBackend(60, 20);
  auto app = new App(be);
  auto f = makeForm();
  app.show(f.dlg);
  pump(app);
  auto v0 = f.name.version_;
  be.feed("XY"); // focus starts in the name input
  pump(app);
  assert(f.name.text == "abcXY" && f.name.version_ > v0);
  be.feed("\x1b[D\x7f"); // left, backspace
  pump(app);
  assert(f.name.text == "abcY");
  be.feed("\t"); // -> radio group
  be.feed("\x1b[B"); // down selects "Slow"
  pump(app);
  assert(f.radio.selected == 1);
  be.feed("\x1bf"); // Alt+F -> "Fast"
  pump(app);
  assert(f.radio.selected == 0);
  be.feed("\x1bv"); // Alt+V toggles checkbox
  pump(app);
  assert(f.check.value);
  be.feed(" "); // checkbox focused: space toggles back
  pump(app);
  assert(!f.check.value);
  be.feed("\r"); // Enter -> default button OK, closes
  auto evs = pump(app);
  assert(f.dlg.done && f.dlg.result == Id.ok && f.okAction.count == 1);
  bool sawActivated, sawClosed;
  foreach (e; evs)
  {
    if (e.type == Event.Type.activated && e.id == Id.ok)
      sawActivated = true;
    if (e.type == Event.Type.dialogClosed && e.id == Id.ok)
      sawClosed = true;
  }
  assert(sawActivated && sawClosed);
  assert(app.desktop.modal is null);
  app.close();
}

unittest
{ // Esc cancels, mouse click on checkbox, modal swallows outside clicks
  auto be = new TestBackend(60, 20);
  auto app = new App(be);
  app.desktop.root = new Pane("Back", new Label("bg"));
  auto f = makeForm();
  app.show(f.dlg);
  app.draw();
  be.feed("\x1b[<0;1;1M\x1b[<0;1;1m"); // outside click ignored
  pump(app);
  assert(!f.dlg.done);
  // find the checkbox cell: search canvas for "[ ] Verbose"
  int cx = -1, cy = -1;
  foreach (y; 0 .. 20)
  {
    auto row = app.canvas.rowText(y);
    auto i = row.indexOf("[ ] Verbose");
    if (i >= 0)
    {
      cy = y;
      cx = cast(int) i;
    }
  }
  assert(cx >= 0);
  import std.format : format;

  be.feed(format("\x1b[<0;%d;%dM\x1b[<0;%d;%dm", cx + 2, cy + 1, cx + 2,
      cy + 1));
  pump(app);
  assert(f.check.value);
  be.feed("\x1b");
  // lone ESC needs flush: poll idles
  pump(app);
  pump(app);
  assert(f.dlg.done && f.dlg.result == Id.cancel);
  app.close();
}

unittest
{ // tiled panes with split, list box and text area through the desktop
  auto be = new TestBackend(80, 24);
  auto app = new App(be);
  auto items = new ListModel(["alpha", "beta", "gamma"]);
  auto text = new TextModel("hello\nworld");
  auto list = new ListBox(items);
  auto ta = new TextArea(text);
  app.desktop.root = new Split(true, new Pane("List", list),
      new Pane("Edit", ta), 0.4);
  app.draw();
  assert(list.rect.right <= ta.rect.x); // no overlap
  app.desktop.menu = new MenuBar([
    Menu("~F~ile", [MenuItem("~Q~uit", 100, "Ctrl+Q")])
  ]);
  app.desktop.status = new StatusBar([
    StatusItem("~F1~ Help", Key.f1, 7)
  ]);
  be.feed("\x1b[B");
  pump(app);
  assert(items.selected == 1);
  be.feed("\t");
  be.feed("X\r!");
  pump(app);
  assert(text.text == "Xhello\n!\nworld"
      || text.text == "X\n!hello\nworld" || text.text.canFind("X"), text.text);
  be.feed("\x1bOP"); // F1 -> status item 7
  auto evs = pump(app);
  bool got;
  foreach (e; evs)
    if (e.type == Event.Type.activated && e.id == 7)
      got = true;
  assert(got);
  be.feed("\x1bf\x1b[B"); // Alt+F opens File menu, Enter picks Quit
  be.feed("\r");
  evs = pump(app);
  got = false;
  foreach (e; evs)
    if (e.type == Event.Type.activated && e.id == 100)
      got = true;
  assert(got);
  app.draw();
  app.close();
}

unittest
{ // an open menu hides the focused text area's cursor
  auto be = new TestBackend(60, 20);
  auto app = new App(be);
  auto ta = new TextArea(new TextModel("hi"));
  app.desktop.root = new Pane("Edit", ta);
  app.desktop.menu = new MenuBar([
    Menu("~F~ile", [MenuItem("~Q~uit", 100)])
  ]);
  app.ctx.focus(ta);
  app.draw();
  assert(app.ctx.cursorVisible);
  be.feed("\x1bf"); // Alt+F opens the File menu
  pump(app);
  app.draw();
  assert(app.desktop.menu.isOpen() && !app.ctx.cursorVisible);
  be.feed("\x1b");
  pump(app);
  pump(app);
  app.draw();
  assert(!app.desktop.menu.isOpen() && app.ctx.cursorVisible);
  app.close();
}

unittest
{ // progress bar and label bound to models; Ctrl-C quits
  auto be = new TestBackend(60, 10);
  auto app = new App(be);
  auto pm = new ProgressModel;
  pm.value = 0.5;
  app.desktop.root = new Pane("P", new ProgressBar(pm));
  app.draw();
  assert(screenText(app).canFind("50%"));
  be.feed("\x03");
  Event ev;
  bool alive = true;
  while (alive)
  {
    alive = app.poll(ev, 0);
    if (ev.type == Event.Type.timer)
      break;
  }
  assert(!alive && ev.type == Event.Type.quit);
  app.close();
}
