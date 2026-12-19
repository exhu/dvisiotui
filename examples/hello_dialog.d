/// A form dialog with inputs, radio group, checkboxes, hotkeys and buttons.
/// Run: dub run --config=hello_dialog
import dvisiotui;
import std.format : format;

enum : int
{
  cmdForm = 100,
  cmdQuit = 101,
  cmdAbout = 102
}

void main()
{
  auto app = new App;
  scope (exit)
    app.close();

  app.desktop.root = new Pane("dvisiotui demo",
      new Label("Welcome to dvisiotui.\n\n" ~ "  F10 / Alt+F  open the menu\n"
        ~ "  Tab          move between controls\n"
        ~ "  Alt+letter   jump to a control (highlighted)\n"
        ~ "  Mouse        click anything\n" ~ "  Ctrl+C       quit"));
  app.desktop.menu = new MenuBar([
    Menu("~F~ile", [
      MenuItem("~F~orm...", cmdForm, "F3"), MenuItem.sep(),
      MenuItem("E~x~it", cmdQuit, "Alt+X")
    ]), Menu("~H~elp", [MenuItem("~A~bout", cmdAbout)]),
  ]);
  app.desktop.status = new StatusBar([
    StatusItem("~F3~ Form", Key.f3, cmdForm),
    StatusItem("~F10~ Menu", Key.none, 0),
  ]);

  Event ev;
  while (app.poll(ev))
  {
    if (ev.type == Event.Type.key && ev.key.isChar('x', Mod.alt))
      break;
    if (ev.type != Event.Type.activated)
      continue;
    switch (ev.id)
    {
    case cmdQuit:
      return;
    case cmdAbout:
      app.messageBox("About",
          "dvisiotui - Turbo Vision flavoured\nTUI library for D.");
      break;
    case cmdForm:
      form(app);
      break;
    default:
      break;
    }
  }
}

void form(App app)
{
  // Models are plain objects; the dialog never calls back into our code.
  auto name = new TextModel("Ada");
  auto pass = new TextModel("");
  auto level = new ChoiceModel(1);
  auto logging = new BoolModel(true);
  auto color = new BoolModel(false);

  auto nameIn = new TextInput(name);
  auto passIn = new TextInput(pass);
  passIn.password = true;
  auto grid = new Grid(2);
  grid.gapY = 1;
  grid.add(new Label("~N~ame:", nameIn));
  grid.add(nameIn);
  grid.add(new Label("~P~assword:", passIn));
  grid.add(passIn);
  grid.add(new Label("Level:"));
  grid.add(new RadioGroup(["~L~ow", "~M~edium", "~H~igh"], level));
  grid.add(new Label("Options:"));
  auto opts = vbox(0);
  opts.add(new Checkbox("Enable lo~g~ging", logging));
  opts.add(new Checkbox("Use ~c~olour", color));
  grid.add(opts);

  auto d = new Dialog("Settings", grid);
  d.addButton("~O~K", Id.ok, true);
  d.addButton("~C~ancel", Id.cancel);
  if (app.runModal(d) == Id.ok)
  {
    app.messageBox("Result",
        format("name=%s  password=%d chars\nlevel=%d  logging=%s  colour=%s",
          name.text, pass.text.length, level.selected, logging.value,
          color.value));
  }
}
