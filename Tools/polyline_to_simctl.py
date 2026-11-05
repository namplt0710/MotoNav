#!/usr/bin/env python3
"""Chuyển polyline (dòng ROUTE_POLYLINE trong log) thành lệnh `xcrun simctl location ... start`."""
import argparse
import math
import re
import sys

R = 6_371_000.0


def decode(encoded):
    coords, index, lat, lon = [], 0, 0, 0
    while index < len(encoded):
        values = []
        for _ in range(2):
            result = shift = 0
            while True:
                if index >= len(encoded):
                    return coords
                b = ord(encoded[index]) - 63
                index += 1
                result |= (b & 0x1F) << shift
                shift += 5
                if b < 0x20:
                    break
            values.append(~(result >> 1) if result & 1 else result >> 1)
        lat += values[0]
        lon += values[1]
        coords.append((lat / 1e5, lon / 1e5))
    return coords


def distance(a, b):
    p1, p2 = math.radians(a[0]), math.radians(b[0])
    dp, dl = p2 - p1, math.radians(b[1] - a[1])
    h = math.sin(dp / 2) ** 2 + math.cos(p1) * math.cos(p2) * math.sin(dl / 2) ** 2
    return 2 * R * math.asin(min(1.0, math.sqrt(h)))


def resample(coords, spacing, max_points):
    if len(coords) < 2:
        return coords
    total = sum(distance(coords[i - 1], coords[i]) for i in range(1, len(coords)))
    spacing = max(spacing, total / (max_points - 1))
    out, carried = [coords[0]], 0.0
    for a, b in zip(coords, coords[1:]):
        seg = distance(a, b)
        pos = spacing - carried
        while seg > 0 and pos <= seg:
            t = pos / seg
            out.append((a[0] + t * (b[0] - a[0]), a[1] + t * (b[1] - a[1])))
            pos += spacing
        carried = seg - (pos - spacing)
    if distance(out[-1], coords[-1]) > 1:
        out.append(coords[-1])
    return out[:max_points]


def main():
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("polyline", nargs="?", help="chuỗi polyline; bỏ trống để đọc stdin")
    parser.add_argument("--udid", default="booted")
    parser.add_argument("--speed", type=float, default=8)
    parser.add_argument("--distance", type=float, default=10)
    parser.add_argument("--spacing", type=float, default=30)
    parser.add_argument("--max-points", type=int, default=300)
    args = parser.parse_args()

    raw = args.polyline if args.polyline is not None else sys.stdin.read()
    raw = raw.strip()
    if "ROUTE_POLYLINE" in raw:
        raw = raw.split("ROUTE_POLYLINE", 1)[1].strip().split()[0]
    # `log show/stream` ghi ký tự "\" thành "\134" (octal); phải giải mã lại, nếu không polyline bị hỏng.
    raw = re.sub(r"\\([0-7]{3})", lambda m: chr(int(m.group(1), 8)), raw)
    coords = decode(raw)
    if len(coords) < 2:
        sys.exit("Polyline cần ít nhất 2 điểm")

    points = resample(coords, args.spacing, args.max_points)
    waypoints = " ".join(f"{lat:.6f},{lon:.6f}" for lat, lon in points)
    print(f"xcrun simctl location {args.udid} start --speed={args.speed:g} --distance={args.distance:g} {waypoints}")


if __name__ == "__main__":
    main()
