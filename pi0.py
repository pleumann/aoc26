#!/usr/bin/env python3
"""Counterpart for .pisend in CSpect, instead of a real Pi Zero.

Opens a virtual serial port and behaves like the NextPi console: prompt "SUP>",
executes commands, receives files.

    ./pi0.py [folder]

The folder is the working directory and stands for /ram on the Pi (default:
./pi0). Then start CSpect with the option -com2=... as shown. Commands run in a
real shell on the Mac! Everything that goes over the line is in pi0.log in the
folder.
"""
import base64, os, pty, re, select, signal, subprocess, sys, tty

PROMPT = b"SUP>"

# Ctrl-D logs out the shell, NextPi logs in again and shows this text.
# ".pisend -q" recognizes the Pi by it.
BANNER = b"\r\nDietPi for the SpecNext\r\n\r\n"

root = os.path.abspath(sys.argv[1] if len(sys.argv) > 1 else "pi0")
os.makedirs(root, exist_ok=True)
log = open(os.path.join(root, "pi0.log"), "ab", buffering=0)

pending = bytearray()                   # received, not processed yet

master, slave = pty.openpty()           # slave stays open, otherwise EIO
tty.setraw(master)
tty.setraw(slave)


def send(data):
    log.write(b"> %r\n" % data)
    while data:
        n = os.write(master, data[:256])
        data = data[n:]


def receive():
    """Returns the incoming bytes one by one."""
    while True:
        if not pending:
            data = os.read(master, 1024)
            log.write(b"< %r\n" % data)
            pending.extend(data)
        yield bytes([pending.pop(0)])


def local(path):
    """/ram/... on the Pi is the working folder."""
    return re.sub(r"/ram(?=/|\b)", lambda m: root, path)


def upload(name, stream):
    """Receives a file in the format of uuencode -m, up to '====' or Ctrl-D."""
    lines, line = [], b""
    for c in stream:
        if c == b"\x04":
            break
        if c in b"\r\n":
            if line == b"====":
                break
            lines.append(line)
            line = b""
        else:
            line += c
    text = b"".join(l for l in lines if not l.startswith(b"begin-base64"))
    data = base64.b64decode(text)
    with open(os.path.join(root, local(name)), "wb") as f:
        f.write(data)
    print("received: %s (%d bytes)" % (name, len(data)), flush=True)


def execute(cmd):
    print("command: %s" % cmd, flush=True)
    p = subprocess.Popen(["/bin/bash", "-c", local(cmd)], cwd=root,
                         stdin=subprocess.DEVNULL,
                         stdout=subprocess.PIPE, stderr=subprocess.STDOUT,
                         start_new_session=True)
    out = p.stdout.fileno()
    while True:
        ready = select.select([out, master], [], [])[0]
        if master in ready:                 # Ctrl-C aborts the command
            data = os.read(master, 1024)
            log.write(b"< %r\n" % data)
            head, stop, tail = data.rpartition(b"\x03")
            if stop:
                os.killpg(p.pid, signal.SIGTERM)
                send(b"^C\r\n")
                pending.clear()
            pending.extend(tail)
        if out in ready:                    # pass on output immediately
            data = os.read(out, 1024)
            if not data:
                break
            send(data.replace(b"\n", b"\r\n"))
    p.wait()


def main():
    print("Pi substitute ready, folder %s" % root)
    print('CSpect option: -com2="%s:115200"' % os.ttyname(slave), flush=True)
    stream, line = receive(), b""
    for c in stream:
        if c in b"\r\n":
            cmd = line.decode("latin-1").strip()
            line = b""
            send(b"\r\n")
            m = re.match(r"nextpi-file_stream\s*>\s*(.+)$", cmd)
            try:
                if m:
                    upload(m.group(1).strip().strip("'\""), stream)
                elif cmd:
                    execute(cmd)
            except Exception as e:
                print("error: %s" % e, flush=True)
                send(("error: %s\r\n" % e).encode())
            send(PROMPT)
        elif c == b"\x04":                  # Ctrl-D: log out and in again
            if not line:
                send(BANNER + PROMPT)
        elif c in b"\x08\x7f":
            line = line[:-1]
        elif c == b"\x03":                  # Ctrl-C: discard the line
            line = b""
            send(b"^C\r\n" + PROMPT)
        elif c >= b" ":
            line += c
            send(c)                         # echo as on a console


try:
    main()
except KeyboardInterrupt:
    pass
