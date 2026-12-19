/// Terminal backends.
module dvisiotui.backend;

public import dvisiotui.backend.ansi;
public import dvisiotui.backend.testing;
import dvisiotui.geometry;

/// Abstraction over the terminal.
interface Backend
{
  /// Current terminal size in cells.
  Size size() @safe;
  /// Put terminal in raw/alternate-screen/mouse mode.
  void enter() @safe;
  /// Restore the terminal.
  void leave() @safe;
  /// Write output (escape sequences and text).
  void write(const(char)[] s) @safe;
  /// Wait up to `timeoutMs` (-1 = forever) and return available bytes (empty on
  /// timeout or interruption).
  const(ubyte)[] read(int timeoutMs) @safe;
  /// True once if the terminal was resized (or hangup signalled) since last
  /// call.
  bool takeResize() @safe;
  /// True if the process was asked to terminate.
  bool quitRequested() @safe;
}
