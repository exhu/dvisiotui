/// Pull-based models: the summary pane re-reads models whenever their version
/// changes.
/// Tiled panes, checkboxes, radio group, list box, no callbacks anywhere.
/// Run: dub run --config=checkboxes
import dvisiotui;
import std.array : join;
import std.format : format;

void main()
{
  auto app = new App;
  scope (exit)
    app.close();

  auto bold = new BoolModel, italic = new BoolModel;
  auto under = new BoolModel(true);
  auto size = new ChoiceModel(1);
  auto fonts = new ListModel([
    "Courier", "Fixed", "Terminus", "Unifont", "Hack", "Iosevka"
  ]);
  auto summary = new TextModel;

  auto left = vbox(1);
  left.add(new Label("Style:"));
  left.add(new Checkbox("~B~old", bold));
  left.add(new Checkbox("~I~talic", italic));
  left.add(new Checkbox("~U~nderline", under));
  left.add(new Label("Size:"));
  left.add(new RadioGroup(["~S~mall", "M~e~dium", "~L~arge"], size));

  auto fl = new ListBox(fonts);
  fl.weightY = 1;
  auto mid = vbox(0);
  mid.add(new Label("~F~ont:", fl));
  mid.add(fl, 1);

  auto out_ = new Label(summary);
  app.desktop.root = new Split(true, new Split(true, new Pane("Options",
      left), new Pane("Fonts", mid), 0.5),
      new Pane("Summary (pulled from models)", out_), 0.65);
  app.desktop.status = new StatusBar([
    StatusItem("~Ctrl+C~ Quit", Key.none, 0)
  ]);

  // Watchers remember the last seen version of each model.
  auto watched = [watch(bold), watch(italic), watch(under)];
  auto wsize = watch(size);
  auto wfont = watch(fonts);
  Event ev;
  do
  {
    bool dirty = wsize.changed() | wfont.changed();
    foreach (ref w; watched)
      dirty |= w.changed();
    if (dirty)
    {
      string[] st;
      if (bold.value)
        st ~= "bold";
      if (italic.value)
        st ~= "italic";
      if (under.value)
        st ~= "underline";
      summary.text = format("Font:  %s\nSize:  %s\nStyle: %s\n\n"
          ~ "Model versions:\n  bold=%d italic=%d\n  size=%d fonts=%d",
          fonts.current,
          ["small", "medium", "large"][size.selected], st.length
          ? st.join(", ") : "plain",
          bold.version_, italic.version_, size.version_, fonts.version_);
    }
  }
  while (app.poll(ev));
}
