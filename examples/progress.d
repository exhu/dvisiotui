/// Timer-driven progress indicator; poll(timeout) returns `timer` events so we
/// can animate.
/// Run: dub run --config=progress
import dvisiotui;
import std.format : format;

enum : int
{
  startId = 100,
  cancelId = 101
}

void main()
{
  auto app = new App;
  scope (exit)
    app.close();

  auto prog = new ProgressModel;
  auto status = new TextModel("Idle");
  auto spinner = "|/-\\";
  auto actStart = new ActionModel;

  auto body_ = vbox(1);
  body_.add(new Label("Copying files..."));
  body_.add(new ProgressBar(prog));
  body_.add(new Label(status));
  auto row = hbox(2);
  row.mainAlign = Align.center;
  auto start = new Button("~S~tart", startId);
  start.action = actStart;
  row.add(start);
  row.add(new Button("~R~eset", cancelId));
  body_.add(row);
  app.desktop.root = new Pane("Progress", body_);
  app.desktop.status = new StatusBar([
    StatusItem("~Tab~ Next", Key.none, 0)
  ]);

  bool running;
  int tick;
  Event ev;
  while (app.poll(ev, running ? 40 : -1))
  {
    if (ev.type == Event.Type.activated)
    {
      if (ev.id == startId)
      {
        running = true;
        prog.value = 0;
      }
      if (ev.id == cancelId)
      {
        running = false;
        prog.value = 0;
        status.text = "Idle";
      }
    }
    if (running && ev.type == Event.Type.timer)
    {
      prog.value = prog.value + 0.01;
      status.text = format("%c working... started %d time(s)",
          spinner[tick++ % 4], actStart.count);
      if (prog.value >= 1)
      {
        running = false;
        status.text = "Done!";
        app.messageBox("Progress", "Finished.");
      }
    }
  }
}
