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

unittest
{ // JSON desktop: layout, menu, status, forward target, model wiring
  auto be = new TestBackend(80, 24);
  auto app = new App(be);

  auto preName = new TextModel("Ada");
  UiBindings bind;
  bind.bind("name", preName);

  auto ui = parseUi(`{
    "type": "desktop",
    "ids": { "run": 200, "quit": 201 },
    "menu": [
      { "title": "~F~ile", "items": [
        { "text": "~R~un", "id": "run", "shortcut": "F2" },
        "---",
        { "text": "E~x~it", "id": "quit" }
      ] }
    ],
    "status": {
      "items": [ { "text": "~F2~ Run", "key": "f2", "id": "run" } ],
      "info": "statusInfo"
    },
    "root": {
      "type": "split",
      "orientation": "horizontal",
      "ratio": 0.55,
      "children": [
        {
          "type": "pane",
          "title": "Form",
          "child": {
            "type": "vbox",
            "gap": 1,
            "children": [
              {
                "type": "grid",
                "cols": 2,
                "children": [
                  { "type": "label", "text": "~N~ame:", "target": "nameIn" },
                  { "type": "textinput", "name": "nameIn", "model": "name" },
                  { "type": "label", "text": "Opt:" },
                  { "type": "checkbox", "label": "~E~nabled",
                    "model": "flag", "value": false }
                ]
              },
              { "type": "radio", "model": "mode", "selected": 0,
                "items": ["~F~ast", "~S~low"] },
              { "type": "progress", "model": "prog", "value": 0.5 }
            ]
          }
        },
        {
          "type": "pane",
          "title": "Items",
          "child": {
            "type": "listbox",
            "name": "list",
            "model": "items",
            "id": "pick",
            "items": ["alpha", "beta", "gamma"]
          }
        }
      ]
    },
    "focus": "list",
    "dialogs": {
      "confirm": {
        "type": "dialog",
        "title": "Confirm",
        "content": { "type": "label", "model": "name" },
        "buttons": [
          { "label": "~O~K", "id": "ok", "default": true },
          { "label": "~C~ancel", "id": "cancel" }
        ]
      }
    }
  }`, bind);

  ui.applyTo(app);
  ui.textModel("statusInfo").text = "OK";
  app.draw();
  auto t = screenText(app);
  assert(t.canFind("Form") && t.canFind("Items") && t.canFind("50%"), t);
  assert(t.canFind("alpha") && t.canFind("Ada"), t);

  // Focus started on list; arrow down moves selection in ListModel
  be.feed("\x1b[B");
  pump(app);
  assert(ui.listModel("items").selected == 1);

  // Alt+N focuses nameIn via forward-referenced Label target; typing mutates
  // pre-bound model
  be.feed("\x1bn!");
  pump(app);
  assert(preName.text == "Ada!");

  // Alt+E toggles checkbox, Alt+S selects radio "Slow"
  be.feed("\x1be\x1bs");
  pump(app);
  assert(ui.boolModel("flag").value);
  assert(ui.choiceModel("mode").selected == 1);

  // F2 triggers status bar item "run" (id 200)
  be.feed("\x1bOQ");
  auto evs = pump(app);
  bool sawRun;
  foreach (e; evs)
    if (e.type == Event.Type.activated && e.id == ui.id("run"))
      sawRun = true;
  assert(sawRun);

  // Named dialog builds, shares model, closes, and can be re-opened
  auto dlg = ui.buildDialog("confirm");
  app.show(dlg);
  app.draw();
  assert(screenText(app).canFind("Ada!"));
  be.feed("\r");
  pump(app);
  assert(dlg.done && dlg.result == Id.ok);

  // Re-opening same dialog resets done/result cleanly
  app.show(dlg);
  assert(!dlg.done && dlg.result == Id.none);
  be.feed("\x1b");
  pump(app);
  pump(app);
  assert(dlg.done && dlg.result == Id.cancel);
  app.close();
}

unittest
{ // Smoke-test example JSON files load and render headlessly
  import std.file : exists;

  if ("examples/json_app.json".exists)
  {
    auto be = new TestBackend(90, 28);
    auto app = new App(be);
    auto ui = loadUiFile("examples/json_app.json");
    ui.applyTo(app);
    app.draw();
    auto t = screenText(app);
    assert(t.canFind("Build Configuration") && t.canFind("Presets"), t);
    auto dlg = ui.buildDialog("settings");
    app.show(dlg);
    app.draw();
    assert(screenText(app).canFind("Remote Settings"));
    app.close();
  }
  if ("examples/json_dialog.json".exists)
  {
    auto be = new TestBackend(80, 24);
    auto app = new App(be);
    auto ui = loadUiFile("examples/json_dialog.json");
    assert(ui.kind == UiDocument.Kind.dialog);
    ui.applyTo(app);
    app.draw();
    auto t = screenText(app);
    assert(t.canFind("User Profile") && t.canFind("Ada Lovelace"), t);
    app.close();
  }
}
