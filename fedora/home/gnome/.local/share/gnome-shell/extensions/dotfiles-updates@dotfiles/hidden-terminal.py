#!/usr/bin/python3 -I
"""hidden-terminal.py <command...>: runs the command in a terminal nobody sees, its output on stdout.

sudo remembers a password by terminal; with none it would ask for it over and over. The terminal is read
to the end whatever happens to stdout: were it left to fill up, the command would freeze half way."""
import os
import pty
import select
import sys
import time

pid, terminal = pty.fork()
if pid == 0:
    os.execvp(sys.argv[1], sys.argv[1:])

status = None
listening = True
ended = 0.0
while True:
    ready = select.select([terminal], [], [], 0.2)[0]
    if ready:
        try:
            data = os.read(terminal, 65536)
        except OSError:
            data = b""
        if not data:
            break
        while data and listening:
            try:
                data = data[os.write(1, data):]
            except OSError:
                listening = False
    if status is None:
        done, code = os.waitpid(pid, os.WNOHANG)
        if done:
            status, ended = code, time.monotonic()
    # something the command left running may hold the terminal open, and the result doesn't wait for it
    elif not ready or time.monotonic() - ended > 2:
        break
if status is None:
    status = os.waitpid(pid, 0)[1]
code = os.waitstatus_to_exitcode(status)
sys.exit(code if code >= 0 else 128 - code)
