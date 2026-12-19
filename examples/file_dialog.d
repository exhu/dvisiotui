/// File open/save dialogs (built-in `fileDialog`) on a tiled desktop.
/// Run: dub run --config=file_dialog
import dvisiotui;
import std.file : getcwd;

enum : int
{
  openId = 100,
  saveId = 101,
  quitId = 102
}

void main()
{
  auto app = new App;
  scope (exit)
    app.close();
  auto info = new TextModel("No file chosen yet.");
  auto body_ = vbox(1);
  body_.add(new Label(info));
  auto row = hbox(2);
  row.add(new Button("~O~pen...", openId));
  row.add(new Button("~S~ave as...", saveId));
  row.add(new Button("~Q~uit", quitId));
  body_.add(row);
  app.desktop.root = new Pane("File dialog demo", body_);

  string dir = getcwd();
  Event ev;
  while (app.poll(ev))
  {
    if (ev.type != Event.Type.activated)
      continue;
    string path;
    switch (ev.id)
    {
    case openId:
      path = fileDialog(app, "Open file", dir);
      break;
    case saveId:
      path = fileDialog(app, "Save file as", dir, true, "untitled.txt");
      break;
    case quitId:
      return;
    default:
      continue;
    }
    info.text = path.length ? "Chosen: " ~ path : "Cancelled.";
  }
}
