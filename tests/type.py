"""type.py <text> <command...>: runs the command on a terminal of its own and types the text once it asks, at
the first ": " or the mark a list has at the row it's on; SIZE=24x80 gives the terminal that many rows and columns; prints what the terminal showed and ends as the command did"""
import fcntl
import os
import pty
import struct
import sys
import termios

typed = sys.argv[1].encode().decode("unicode_escape").encode()
pid, terminal = pty.fork()
if pid == 0:
    if size := os.environ.get("SIZE"):
        fcntl.ioctl(0, termios.TIOCSWINSZ, struct.pack("HHHH", *map(int, size.split("x")), 0, 0))
    os.execvp(sys.argv[2], sys.argv[2:])
shown = b""
while True:
    try:
        new = os.read(terminal, 4096)
    except OSError:
        break
    if not new:
        break
    shown += new
    if typed and (b": " in shown or "❯".encode() in shown):
        os.write(terminal, typed)
        typed = b""
sys.stdout.write(shown.decode(errors="replace").replace("\r\n", "\n"))
sys.exit(os.waitstatus_to_exitcode(os.waitpid(pid, 0)[1]))
