"""Exercise Linux adapter packet validation and watchdog without an input device."""
import select
import socket
import subprocess
import sys


def expect_output(adapter, expected):
    if not select.select([adapter.stdout], [], [], 3)[0]:
        raise RuntimeError(f"Timed out waiting for {expected!r}")
    line = adapter.stdout.readline().strip()
    if line != expected:
        raise RuntimeError(f"Expected {expected!r}, received {line!r}")


def main():
    with subprocess.Popen(
        [sys.argv[1], "--monitor"], stdout=subprocess.PIPE, bufsize=0
    ) as adapter, socket.socket(socket.AF_INET, socket.SOCK_DGRAM) as sender:
        sender.connect(("127.0.0.1", 34379))
        try:
            expect_output(adapter, b"Listening without hardware output")
            sender.sendall(b"RL\x01\xc8")
            expect_output(adapter, b"force 4915")
            sender.sendall(b"RL\x01\x00")
            expect_output(adapter, b"force -4915")
            sender.sendall(b"RL\x01\x64")
            expect_output(adapter, b"force 0")

            sender.sendall(b"RL\x01\xc8")
            expect_output(adapter, b"force 4915")
            sender.sendall(b"RL\x01\xff")
            expect_output(adapter, b"force 0")

            sender.sendall(b"RL\x01\x9a")
            expect_output(adapter, b"force 2654")
            expect_output(adapter, b"force 0")
            print("PASS wheel adapter force limits, explicit stop, malformed packet and watchdog")
        finally:
            adapter.terminate()
    if adapter.returncode != 0:
        raise RuntimeError(f"Adapter exited with {adapter.returncode}")


if __name__ == "__main__":
    main()
