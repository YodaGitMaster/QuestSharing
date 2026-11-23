"""Screen telemetry codecs and bounded strip search; no Windows or extra packages required."""
import binascii
import math
from dataclasses import dataclass

SCAN_WIDTH, SCAN_HEIGHT = 2048, 192


@dataclass(frozen=True)
class Frame:
    sequence: int
    flags: int
    error: float
    distance: float
    protocol: int = 1
    context: int = 0
    route_token: int = 0
    enemy_token: int = 0
    mob_left_error: float = 0
    mob_left_distance: float = 0
    mob_right_error: float = 0
    mob_right_distance: float = 0
    mob_rejoin_error: float = 0
    mob_rejoin_distance: float = 0
    cross_track: float = 0
    mob_plan: int = 0


def palette(rgb):
    if len(rgb) != 3 or any(not 0 <= v <= 255 or 80 < v < 175 for v in rgb):
        return None
    return (4 if rgb[0] >= 128 else 0) | (2 if rgb[1] >= 128 else 0) | (1 if rgb[2] >= 128 else 0)


def decode_colors(colors):
    """CRC-checked palette v2, or exact-byte legacy v1; never guess payload bytes."""
    context=route_token=enemy_token=0
    mob=[0]*8
    if len(colors) in (30,35,59):
        values = [palette(color) for color in colors]
        if any(v is None for v in values) or values[:3] != [5, 3, 6]:
            return None
        bits = "".join(format(v, "03b") for v in values[3:])
        length = 168 if len(colors)==59 else 96 if len(colors)==35 else 80
        if bits[length:] and bits[length:] != "0":
            return None
        data = [int(bits[i:i + 8], 2) for i in range(0, length, 8)]
        protocol = 4 if len(colors)==59 else 3 if len(colors)==35 else 2
        end=19 if protocol==4 else 10 if protocol==3 else 8
        if data[0] != protocol or data[3] & ~(127 if protocol==4 else 7) or binascii.crc_hqx(bytes(data[:end]), 0xFFFF) != data[end] + 256 * data[end+1]:
            return None
        if protocol>=3: context,route_token=data[8:10]
        if protocol==4:
            enemy_token=data[10]
            mob=[data[11]/255*math.tau-math.pi,data[12]/10,data[13]/255*math.tau-math.pi,data[14]/10,
                 data[15]/255*math.tau-math.pi,data[16]/10,(data[17]-128)/10,data[18]]
    elif len(colors) == 5:
        if tuple(colors[0]) != (33, 212, 99) or tuple(colors[1]) != (221, 51, 173):
            return None
        data = [value for color in colors[2:] for value in color]
        if len(data) != 9 or any(type(v) is not int or not 0 <= v <= 255 for v in data):
            return None
        checksum = 0
        for value in data[:8]:
            checksum ^= value
        if checksum != data[8] or data[0] != 1 or data[3] & ~7:
            return None
        protocol = 1
    else:
        return None
    angle = data[4] + 256 * data[5]
    return Frame(data[1] + 256 * data[2], data[3], angle / 65535 * math.tau - math.pi,
                 (data[6] + 256 * data[7]) / 10, protocol, context, route_token, enemy_token,*mob)


@dataclass(frozen=True)
class Image:
    width: int
    height: int
    bgra: bytes

    def __post_init__(self):
        if self.width < 1 or self.height < 1 or len(self.bgra) != self.width * self.height * 4:
            raise ValueError("Invalid screen image dimensions or buffer length")

    def rgb(self, x, y):
        if not (0 <= x < self.width and 0 <= y < self.height):
            return None
        offset = (y * self.width + x) * 4
        return self.bgra[offset + 2], self.bgra[offset + 1], self.bgra[offset]


@dataclass(frozen=True)
class Location:
    x: int
    y: int
    size: float
    height: int
    protocol: int


def _read_at(image, location):
    count = 59 if location.protocol==4 else 35 if location.protocol==3 else 30 if location.protocol == 2 else 5
    if location.x < 0 or location.y < 0 or location.x + count * location.size > image.width:
        return None
    y = location.y + location.height // 2
    if y >= image.height:
        return None
    colors = []
    for i in range(count):
        x = int(location.x + (i + .5) * location.size)
        if location.protocol >= 2:
            # Read interiors, not anti-aliased cell edges; average small patches like the fishing watcher.
            patch = [image.rgb(x + dx, y + dy) for dy in (-1, 0, 1) for dx in (-1, 0, 1)]
            if any(pixel is None for pixel in patch):
                return None
            colors.append(tuple(round(sum(pixel[c] for pixel in patch) / 9) for c in range(3)))
        else:
            color = image.rgb(x, y)
            if color is None:
                return None
            colors.append(color)
    return decode_colors(colors)


def locate_strip(image, hint=None, search=True):
    """Find a validated strip at different positions/scales; cap marker candidates and cache success."""
    if hint is not None:
        packet = _read_at(image, hint)
        if packet is not None:
            return packet, hint
    if not search:
        return None, None
    tried = set()
    for y in range(0, min(image.height, SCAN_HEIGHT), 2):
        for x in range(0, min(image.width, SCAN_WIDTH), 2):
            color = image.rgb(x, y)
            kind = 4 if palette(color) == 5 else 1 if color == (33, 212, 99) else 0
            if not kind:
                continue

            def marker(px, py):
                rgb = image.rgb(px, py)
                return rgb is not None and (palette(rgb) == 5 if kind >= 2 else rgb == (33, 212, 99))

            left, top = x, y
            while left > 0 and marker(left - 1, y):
                left -= 1
            while top > 0 and marker(left, top - 1):
                top -= 1
            width = height = 0
            while left + width < image.width and marker(left + width, y):
                width += 1
            while top + height < image.height and marker(x, top + height):
                height += 1
            key = left, top, width, height, kind
            if key in tried:
                continue
            tried.add(key)
            if len(tried) > 64:
                return None, None
            if not (3 <= width <= 40 and 3 <= height <= 40):
                continue
            # Pixel rounding may alternate cell widths at fractional UI/display scale.
            for offset in (0, -.25, .25, -.5, .5, -.75, .75, -1, 1):
                size = width + offset
                if size < 3:
                    continue
                for protocol in ((4,3,2) if kind>=2 else (1,)):
                    location = Location(left, top, size, height, protocol)
                    packet = _read_at(image, location)
                    if packet is not None:
                        return packet, location
    return None, None
