/// In-memory backend for tests.
module dvisiotui.backend.testing;

import dvisiotui.backend;
import dvisiotui.geometry;

@safe final class TestBackend : Backend
{
  Size sz;
  string output;
  const(ubyte)[][] inputs;
  bool resized;

  this(int w = 80, int h = 25)
  {
    sz = Size(w, h);
  }

  /// Queue bytes to be returned by the next read.
  void feed(string s)
  {
    inputs ~= cast(const(ubyte)[]) s;
  }

  Size size()
  {
    return sz;
  }

  void enter()
  {
  }

  void leave()
  {
  }

  void write(const(char)[] s)
  {
    output ~= s;
  }

  const(ubyte)[] read(int timeoutMs)
  {
    if (inputs.length == 0)
      return null;
    auto r = inputs[0];
    inputs = inputs[1 .. $];
    return r;
  }

  bool takeResize()
  {
    auto r = resized;
    resized = false;
    return r;
  }

  bool quitRequested()
  {
    return false;
  }
}
