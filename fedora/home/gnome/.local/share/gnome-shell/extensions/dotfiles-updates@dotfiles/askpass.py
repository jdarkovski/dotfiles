#!/usr/bin/python3 -I
"""askpass.py: what sudo runs for the password: asks the update window, over its socket, and prints it."""
import os
import socket
import sys

with socket.socket(socket.AF_UNIX) as window:
    window.connect(os.environ["DOT_ASKPASS_SOCKET"])
    answer = b""
    while part := window.recv(4096):
        answer += part
# no answer: the window was closed
if not answer:
    sys.exit(1)
sys.stdout.buffer.write(answer)
