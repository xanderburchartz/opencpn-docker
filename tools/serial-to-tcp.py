#!/usr/bin/env python3
"""Share a serial port (USB GPS, NMEA 0183 multiplexer, Actisense NGT-1, YD USB gateway)
as a TCP server, so OpenCPN in Docker can reach it.

Needs: Python 3 and pyserial  (pip install pyserial)

  macOS:   python3 serial-to-tcp.py /dev/cu.usbserial-XXXX 4800
  Windows: py serial-to-tcp.py COM3 4800
  List:    python3 serial-to-tcp.py --list

In OpenCPN: Connections > Network > TCP, address host.docker.internal, port 10200.
Data flows both ways (also sending to the autopilot).
"""
import argparse, socket, sys, threading

try:
    import serial
    from serial.tools import list_ports
except ImportError:
    sys.exit("pyserial is missing: pip install pyserial")

clients, lock = [], threading.Lock()

def serial_reader(ser):
    while True:
        data = ser.read(ser.in_waiting or 1)
        if not data:
            continue
        with lock:
            for c in clients[:]:
                try:
                    c.sendall(data)
                except OSError:
                    clients.remove(c)

def client_reader(conn, ser):
    try:
        while (data := conn.recv(4096)):
            ser.write(data)
    except OSError:
        pass
    finally:
        with lock:
            if conn in clients:
                clients.remove(conn)
        conn.close()

def main():
    p = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter)
    p.add_argument("port", nargs="?", help="serial port, for example /dev/cu.usbserial-1410 or COM3")
    p.add_argument("baud", nargs="?", type=int, default=4800, help="baud rate (GPS 4800, AIS 38400, NGT-1 115200)")
    p.add_argument("--tcp", type=int, default=10200, help="TCP port on this computer (default 10200)")
    p.add_argument("--list", "--lijst", dest="list", action="store_true", help="show available serial ports")
    a = p.parse_args()
    if a.list or not a.port:
        for port in list_ports.comports():
            print(f"{port.device}\t{port.description}")
        return
    ser = serial.Serial(a.port, a.baud, timeout=1)
    threading.Thread(target=serial_reader, args=(ser,), daemon=True).start()
    srv = socket.socket(socket.AF_INET, socket.SOCK_STREAM)
    srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0", a.tcp))
    srv.listen()
    print(f"{a.port} @ {a.baud} baud available on TCP port {a.tcp}. Stop with Ctrl+C.")
    while True:
        conn, addr = srv.accept()
        print("connected:", addr[0])
        with lock:
            clients.append(conn)
        threading.Thread(target=client_reader, args=(conn, ser), daemon=True).start()

if __name__ == "__main__":
    try:
        main()
    except KeyboardInterrupt:
        pass
