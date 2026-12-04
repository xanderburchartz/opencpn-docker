#!/usr/bin/env python3
"""Simple NMEA 0183 test source (standard library only).
Sails in a circle and sends RMC/GGA/VTG/HDT once per second:
  - as a TCP server on port 10300 (OpenCPN: TCP, host.docker.internal:10300)
  - and/or via UDP to an address (--udp 127.0.0.1:10110)
Also prints what OpenCPN sends back (to test output connections).

  python3 nmea-simulator.py --lat 52.46 --lon 4.62 --udp 127.0.0.1:10110
"""
import argparse, math, socket, threading, time
from datetime import datetime, timezone

def cs(s):
    c = 0
    for ch in s:
        c ^= ord(ch)
    return f"${s}*{c:02X}\r\n"

def fmt(v, deg_digits, pos, neg):
    h = pos if v >= 0 else neg
    v = abs(v); d = int(v); m = (v - d) * 60
    return f"{d:0{deg_digits}d}{m:07.4f}", h

def main():
    p = argparse.ArgumentParser()
    p.add_argument("--lat", type=float, default=52.465)
    p.add_argument("--lon", type=float, default=4.60)
    p.add_argument("--tcp", type=int, default=10300)
    p.add_argument("--udp", help="host:port, for example 127.0.0.1:10110")
    p.add_argument("--sog", type=float, default=6.0)
    a = p.parse_args()
    clients = []
    srv = socket.socket(); srv.setsockopt(socket.SOL_SOCKET, socket.SO_REUSEADDR, 1)
    srv.bind(("0.0.0.0", a.tcp)); srv.listen()
    def accept():
        while True:
            c, addr = srv.accept(); clients.append(c); print("TCP-client:", addr[0])
            def rd(c=c):
                try:
                    while (d := c.recv(4096)):
                        print("RECEIVED:", d.decode(errors="replace").strip())
                except OSError:
                    pass
            threading.Thread(target=rd, daemon=True).start()
    threading.Thread(target=accept, daemon=True).start()
    us = None
    if a.udp:
        h, pt = a.udp.rsplit(":", 1); us = (socket.socket(socket.AF_INET, socket.SOCK_DGRAM), (h, int(pt)))
    lat, lon, t0 = a.lat, a.lon, time.time()
    print(f"NMEA-simulator: TCP {a.tcp}" + (f", UDP to {a.udp}" if a.udp else ""))
    while True:
        cog = (time.time() - t0) * 1.0 % 360  # slow turn, 1 degree per second
        d = a.sog / 3600 / 60  # degrees per second
        lat += d * math.cos(math.radians(cog)); lon += d * math.sin(math.radians(cog)) / math.cos(math.radians(lat))
        now = datetime.now(timezone.utc)
        hms, dmy = now.strftime("%H%M%S.00"), now.strftime("%d%m%y")
        la, lah = fmt(lat, 2, "N", "S"); lo, loh = fmt(lon, 3, "E", "W")
        msg = "".join([
            cs(f"GPRMC,{hms},A,{la},{lah},{lo},{loh},{a.sog:.1f},{cog:.1f},{dmy},,,A"),
            cs(f"GPGGA,{hms},{la},{lah},{lo},{loh},1,08,0.9,2.0,M,46.0,M,,"),
            cs(f"GPVTG,{cog:.1f},T,,M,{a.sog:.1f},N,{a.sog*1.852:.1f},K,A"),
            cs(f"HEHDT,{cog:.1f},T"),
        ]).encode()
        for c in clients[:]:
            try: c.sendall(msg)
            except OSError: clients.remove(c)
        if us: us[0].sendto(msg, us[1])
        time.sleep(1)

if __name__ == "__main__":
    try: main()
    except KeyboardInterrupt: pass
