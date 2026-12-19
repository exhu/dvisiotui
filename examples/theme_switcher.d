/// Switch between built-in themes (including ASCII-only) at runtime.
/// Run: dub run --config=theme_switcher
import dvisiotui;

enum
{
  applyId = 100
}

void main()
{
  auto app = new App;
  scope (exit)
    app.close();

  Theme[] themes = [
    turboVision(), turboVisionAscii(), monochrome(), midnight()
  ];
  string[] names;
  foreach (t; themes)
    names ~= t.name;
  auto choice = new ChoiceModel(0);
  auto check = new BoolModel(true);
  auto text = new TextModel("Type here");
  auto items = new ListModel(["one", "two", "three", "four"]);
  auto prog = new ProgressModel;
  prog.value = 0.6;

  auto picker = vbox(1);
  picker.add(new Label("Theme:"));
  picker.add(new RadioGroup(names, choice));

  auto sample = vbox(1);
  sample.add(new Checkbox("A ~c~heckbox", check));
  auto inp = new TextInput(text);
  sample.add(new Label("~I~nput:", inp));
  sample.add(inp);
  sample.add(new ProgressBar(prog));
  auto lb = new ListBox(items);
  lb.prefHeight = 4;
  sample.add(lb);
  auto br = hbox(2);
  br.add(new Button("~O~K", applyId));
  br.add(new Button("~C~ancel", 0));
  sample.add(br);

  app.desktop.root = new Split(true, new Pane("Themes", picker),
      new Pane("Preview", sample), 0.35);
  app.desktop.menu = new MenuBar([
    Menu("~D~ialog", [MenuItem("~S~how dialog", 200)])
  ]);
  app.desktop.status = new StatusBar([
    StatusItem("~F10~ Menu", Key.none, 0)
  ]);

  auto w = watch(choice);
  Event ev;
  while (app.poll(ev))
  {
    if (w.changed())
      app.theme = themes[choice.selected];
    if (ev.type == Event.Type.activated && ev.id == 200)
      app.messageBox("Modal dialog",
          "Frames, shadows and buttons\nfollow the active theme.",
          ["~O~K", "~C~ancel"]);
  }
}
