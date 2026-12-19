/// POSIX termios + ANSI/xterm backend.
module dvisiotui.backend.ansi;

import dvisiotui.backend;
import dvisiotui.geometry;
import core.sys.posix.termios;
import core.sys.posix.unistd;
import core.sys.posix.poll;
import core.sys.posix.signal;
import core.sys.posix.sys.ioctl;
import core.stdc.errno;
import core.stdc.stdlib : getenv;
import core.stdc.string : strlen;

private __gshared bool gResized, gQuit;
private enum SIGWINCH_ = 28; // Linux/macOS value

extern (C) private void onWinch(int) nothrow @nogc
{
  gResized = true;
}

extern (C) private void onTerm(int) nothrow @nogc
{
  gQuit = true;
}

final class AnsiBackend : Backend
{
  private termios saved;
  private bool active;

  Size size() @trusted
  {
    winsize ws;
    if (ioctl(STDOUT_FILENO, TIOCGWINSZ, &ws) == 0 && ws.ws_col > 0)
      return Size(ws.ws_col, ws.ws_row);
    return Size(80, 25);
  }

  /// True if the terminal advertises 24-bit colour.
  static bool trueColorSupported() @trusted
  {
    auto p = getenv("COLORTERM");
    if (p is null)
      return false;
    auto s = p[0 .. strlen(p)];
    return s == "truecolor" || s == "24bit";
  }

  void enter() @trusted
  {
    if (active)
      return;
    tcgetattr(STDIN_FILENO, &saved);
    termios raw = saved;
    raw.c_iflag &= ~(BRKINT | ICRNL | INPCK | ISTRIP | IXON);
    raw.c_oflag &= ~OPOST;
    raw.c_cflag |= CS8;
    raw.c_lflag &= ~(ECHO | ICANON | IEXTEN | ISIG);
    raw.c_cc[VMIN] = 0;
    raw.c_cc[VTIME] = 0;
    tcsetattr(STDIN_FILENO, TCSAFLUSH, &raw);
    sigaction_t sa;
    sa.sa_handler = &onWinch;
    sigaction(SIGWINCH_, &sa, null);
    sigaction_t st;
    st.sa_handler = &onTerm;
    sigaction(SIGTERM, &st, null);
    sigaction(SIGHUP, &st, null);
    // alt screen, hide cursor, mouse (any-motion off: buttons+drag), SGR mouse
    // encoding
    write("\x1b[?1049h\x1b[?25l\x1b[?1000h\x1b[?1002h\x1b[?1006h\x1b[2J");
    active = true;
  }

  void leave() @trusted
  {
    if (!active)
      return;
    write("\x1b[0m\x1b[?1006l\x1b[?1002l\x1b[?1000l\x1b[?25h\x1b[?1049l");
    tcsetattr(STDIN_FILENO, TCSAFLUSH, &saved);
    active = false;
  }

  void write(const(char)[] s) @trusted
  {
    while (s.length)
    {
      auto n = core.sys.posix.unistd.write(STDOUT_FILENO, s.ptr, s.length);
      if (n < 0)
      {
        if (errno == EINTR || errno == EAGAIN)
          continue;
        return;
      }
      s = s[n .. $];
    }
  }

  private ubyte[4096] rbuf;

  const(ubyte)[] read(int timeoutMs) @trusted
  {
    pollfd pf;
    pf.fd = STDIN_FILENO;
    pf.events = POLLIN;
    immutable r = poll(&pf, 1, timeoutMs);
    if (r <= 0)
      return null;
    auto n = core.sys.posix.unistd.read(STDIN_FILENO, rbuf.ptr, rbuf.length);
    if (n <= 0)
      return null;
    return rbuf[0 .. n];
  }

  bool takeResize() @trusted
  {
    auto r = gResized;
    gResized = false;
    return r;
  }

  bool quitRequested() @trusted
  {
    return gQuit;
  }
}
