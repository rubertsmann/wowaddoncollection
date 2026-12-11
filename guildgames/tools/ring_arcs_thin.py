"""Writes UI/Textures/RingArcsThin.tga: 64 arcs of a thin white ring in an 8 x 8 grid (cell n shows n/64 of the ring,
clockwise from 12 o'clock, row by row), the same layout as RingArcs.tga. Anti-aliased by 4 x 4 supersampling.
Run from the guildgames folder:  python tools/ring_arcs_thin.py
"""
import struct

import numpy

SIZE, COLUMNS, SAMPLES = 1024, 8, 4
CELL = SIZE // COLUMNS
OUTER = CELL / 2 - 1.5          # one pixel and a half of margin in each cell
INNER = OUTER * (1 - 0.072)     # the ring is 3.6 % of its diameter thick


def cell_alpha(share):
    offsets = (numpy.arange(CELL * SAMPLES) + 0.5) / SAMPLES - CELL / 2
    x, y = numpy.meshgrid(offsets, offsets)
    radius = numpy.hypot(x, y)
    angle = numpy.degrees(numpy.arctan2(x, -y)) % 360       # clockwise from 12 o'clock (y grows downwards)
    inside = (radius >= INNER) & (radius <= OUTER) & (angle <= share * 360 + 1e-9)
    return inside.reshape(CELL, SAMPLES, CELL, SAMPLES).mean(axis=(1, 3))


def main():
    alpha = numpy.zeros((SIZE, SIZE))
    for index in range(COLUMNS * COLUMNS):
        row, column = divmod(index, COLUMNS)
        alpha[row * CELL:(row + 1) * CELL, column * CELL:(column + 1) * CELL] = cell_alpha((index + 1) / (COLUMNS * COLUMNS))
    pixels = numpy.zeros((SIZE, SIZE, 4), dtype=numpy.uint8)
    pixels[..., 0:3] = 255
    pixels[..., 3] = numpy.round(alpha * 255).astype(numpy.uint8)
    header = struct.pack("<BBBHHBHHHHBB", 0, 0, 2, 0, 0, 0, 0, 0, SIZE, SIZE, 32, 0x28)   # BGRA, origin top left
    with open("UI/Textures/RingArcsThin.tga", "wb") as handle:
        handle.write(header)
        handle.write(pixels.tobytes())


if __name__ == "__main__":
    main()
