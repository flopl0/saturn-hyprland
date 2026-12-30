import os
import socket
from pathlib import Path

path = Path(os.environ["XDG_RUNTIME_DIR"]) / "saturn-motion.sock"
with socket.socket(socket.AF_UNIX, socket.SOCK_DGRAM) as sock:
    path.unlink(missing_ok=True)
    sock.bind(str(path))
    while True:
        print(sock.recv(96).decode("ascii", "ignore"), flush=True)
