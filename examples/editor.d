/// A small text editor: menu bar, status bar, text area, file dialogs and a
/// find prompt.
/// Run: dub run --config=editor -- [file]
import dvisiotui;
import std.file : readText, write, exists, getcwd;
import std.path : baseName, dirName;
import std.format : format;

enum : int
{
  cmdNew = 100,
  cmdOpen,
  cmdSave,
  cmdSaveAs,
  cmdQuit,
  cmdFind,
  cmdFindNext,
  cmdGoto,
  cmdAbout,
}

void main(string[] args)
{
  auto app = new App;
  scope (exit)
    app.close();

  auto doc = new TextModel("");
  auto ta = new TextArea(doc);
  auto pos = new TextModel;
  auto pane = new Pane("Untitled", ta);
  string path;
  string lastFind;
  uint savedVersion = doc.version_;

  app.desktop.root = pane;
  app.desktop.menu = new MenuBar([
    Menu("~F~ile", [
      MenuItem("~N~ew", cmdNew), MenuItem("~O~pen...", cmdOpen, "F3"),
      MenuItem("~S~ave", cmdSave, "F2"),
      MenuItem("Save ~a~s...", cmdSaveAs), MenuItem.sep(),
      MenuItem("E~x~it", cmdQuit, "")
    ]),
    Menu("~E~dit", [
      MenuItem("~F~ind...", cmdFind, "F7"),
      MenuItem("Find ~n~ext", cmdFindNext, "F8"),
      MenuItem("~G~o to line...", cmdGoto)
    ]), Menu("~H~elp", [MenuItem("~A~bout", cmdAbout)]),
  ]);
  auto sb = new StatusBar([
    StatusItem("~F2~ Save", Key.f2, cmdSave),
    StatusItem("~F3~ Open", Key.f3, cmdOpen),
    StatusItem("~F7~ Find", Key.f7, cmdFind),
    StatusItem("~F8~ Next", Key.f8, cmdFindNext),
  ]);
  sb.info = pos;
  app.desktop.status = sb;

  void load(string p)
  {
    try
    {
      doc.text = readText(p);
      path = p;
      savedVersion = doc.version_;
      pane.title = baseName(p);
      ta.gotoLine(0);
    }
    catch (Exception e)
    {
      app.messageBox("Error", e.msg);
    }
  }

  bool save(string p)
  {
    try
    {
      write(p, doc.text);
      path = p;
      savedVersion = doc.version_;
      pane.title = baseName(p);
      return true;
    }
    catch (Exception e)
    {
      app.messageBox("Error", e.msg);
      return false;
    }
  }

  bool saveAs()
  {
    auto p = fileDialog(app, "Save as", path.length ? dirName(path) : getcwd(),
        true, path.length ? baseName(path) : "untitled.txt");
    return p.length && save(p);
  }

  bool confirmDiscard()
  {
    if (doc.version_ == savedVersion)
      return true;
    immutable r = app.messageBox("Unsaved changes",
        "Discard changes?", ["~Y~es", "~N~o"], [Id.yes, Id.no]);
    return r == Id.yes;
  }

  void find()
  {
    if (!ta.find(lastFind))
      app.messageBox("Find", "Not found: " ~ lastFind);
  }

  if (args.length > 1 && args[1].exists)
    load(args[1]);
  app.ctx.focus(ta);

  Event ev;
  while (app.poll(ev))
  {
    pos.text = format("Ln %d, Col %d %s ", ta.cursorRow + 1,
        ta.cursorCol + 1, doc.version_ != savedVersion ? "*" : " ");
    if (ev.type != Event.Type.activated)
      continue;
    switch (ev.id)
    {
    case cmdNew:
      if (confirmDiscard())
      {
        doc.text = "";
        path = "";
        pane.title = "Untitled";
        savedVersion = doc.version_;
      }
      break;
    case cmdOpen:
      if (confirmDiscard())
      {
        auto p = fileDialog(app, "Open",
            path.length ? dirName(path) : getcwd());
        if (p.length)
          load(p);
      }
      break;
    case cmdSave:
      if (path.length)
        save(path);
      else
        saveAs();
      break;
    case cmdSaveAs:
      saveAs();
      break;
    case cmdFind:
      if (app.inputBox("Find", "~T~ext to find:", lastFind))
        find();
      break;
    case cmdFindNext:
      if (lastFind.length)
        find();
      break;
    case cmdGoto:
      {
        string n;
        if (app.inputBox("Go to line", "~L~ine number:", n))
        {
          import std.conv : to;

          try
            ta.gotoLine(n.to!int - 1);
          catch (Exception)
          {
          }
        }
        break;
      }
    case cmdAbout:
      app.messageBox("About", "dvisiotui editor demo");
      break;
    case cmdQuit:
      if (confirmDiscard())
        return;
      break;
    default:
      break;
    }
  }
}
