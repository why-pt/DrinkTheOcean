"""Build a native 12288px seamless RGB data tile: wood, canvas, brushed metal."""
from argparse import ArgumentParser
from pathlib import Path
from struct import pack
import zlib

import numpy as np

SIZE = 12288
PHI = np.float32(2 * np.pi)
SLAB = 64


def strips(size: int, legacy: bool = False, previous: bool = False):
    # Keep the original lattice order and seeds, independently of output size.
    rng = np.random.default_rng(12873)
    original = [(8, 39), (29, 173), (23, 137), (91, 331), (131, 147),
                (16, 23), (41, 410), (10, 620), (350, 425)]
    tables = [rng.random((rows, columns), dtype=np.float32) for columns, rows in original]
    fine = np.random.default_rng(159122)
    new = [(71, 1073), (1103, 1103), (51, 1499)]
    tables.extend(fine.random((rows, columns), dtype=np.float32) for columns, rows in new)
    x = (np.arange(size, dtype=np.float32) / np.float32(size))[None, :]
    detail12 = size >= 12288 and not legacy and not previous
    if detail12:
        layers12 = np.random.default_rng(541997)
        tables.extend(layers12.random((rows, columns), dtype=np.float32)
                      for columns, rows in [(69, 2999), (1951, 1951), (73, 3137)])

    def noise(lattice: int, y: np.ndarray) -> np.ndarray:
        tex = tables[lattice]
        rows, columns = tex.shape
        xx, yy = x * columns, y * rows
        a, b = xx.astype(np.int32), yy.astype(np.int32)
        u, v = xx - a.astype(np.float32), yy - b.astype(np.float32)
        u, v = u * u * (3 - 2 * u), v * v * (3 - 2 * v)
        ae, be = (a + 1) % columns, (b + 1) % rows
        return ((1 - u) * tex[b, a] + u * tex[b, ae]) * (1 - v) + (
            (1 - u) * tex[be, a] + u * tex[be, ae]) * v

    def encode(value: np.ndarray) -> np.ndarray:
        return (np.clip(value, 0, 1) * 255 + 0.5).astype(np.uint8)

    vertical = np.cos(PHI * (x * 108)) ** 6
    drift = np.sin(x * PHI * 3)
    for first in range(0, size, SLAB):
        last = min(first + SLAB, size)
        strip = np.empty((last - first, size, 3), dtype=np.uint8)
        y = (np.arange(first, last, dtype=np.float32) / np.float32(size))[:, None]
        warp = noise(0, y) - 0.5
        woodline = np.sin(PHI * (y * 107 + 1.65 * warp + 0.23 * drift))
        wood = 0.53 + 0.18 * woodline * (0.36 + noise(1, y) * 0.64)
        wood += 0.18 * (noise(2, y) - 0.5) + 0.11 * (noise(3, y) - 0.5)
        if not legacy:
            wood += 0.027 * (noise(9, y) - 0.5)
            wood += 0.012 * np.sin(PHI * (y * 761 + 0.39 * drift + warp * 1.1))
        if detail12:
            wood += 0.016 * (noise(12, y) - 0.5)
            wood += 0.0075 * np.sin(PHI * (y * 3559 + 1.15 * warp + 0.27 * drift))
        strip[:, :, 0] = encode(wood)

        horizontal = np.cos(PHI * (y * 128)) ** 6
        crossing = np.cos(PHI * (x * 54 + y * 64))
        cloth = 0.46 + 0.36 * (vertical + horizontal) / 2 + crossing * (vertical - horizontal) * 0.075
        cloth += 0.20 * (noise(4, y) - 0.5) + 0.08 * (noise(5, y) - 0.5)
        if not legacy:
            cloth += 0.047 * (noise(10, y) - 0.5)
            cloth += 0.008 * np.sin(PHI * (x * 687 + y * 613))
        if detail12:
            cloth += 0.019 * (noise(13, y) - 0.5)
            cloth += 0.0065 * np.sin(PHI * (x * 3251 + y * 2377))
        strip[:, :, 1] = encode(cloth)

        brushed = 0.50 + 0.25 * (noise(6, y) - 0.5)
        brushed += 0.30 * (noise(7, y) - 0.5) + 0.13 * (noise(8, y) - 0.5)
        if not legacy:
            brushed += 0.042 * (noise(11, y) - 0.5)
            brushed += 0.010 * np.sin(PHI * (y * 1133 + 0.24 * drift))
        if detail12:
            brushed += 0.016 * (noise(14, y) - 0.5)
            brushed += 0.007 * np.sin(PHI * (y * 3907 + 0.41 * drift))
        strip[:, :, 2] = encode(brushed)
        yield strip


def write_png(path: Path, size: int, rows) -> None:
    """Encode RGB8 scanlines in a single PNG zlib stream, with bounded workspace."""
    temp = path.with_suffix(".png.part")
    try:
        with temp.open("wb") as file:
            def chunk(kind: bytes, payload: bytes) -> None:
                file.write(pack(">I", len(payload)))
                file.write(kind)
                file.write(payload)
                file.write(pack(">I", zlib.crc32(payload, zlib.crc32(kind))))
            file.write(b"\x89PNG\r\n\x1a\n")
            chunk(b"IHDR", pack(">IIBBBBB", size, size, 8, 2, 0, 0, 0))
            encoder = zlib.compressobj(5)
            prior = np.zeros(size * 3, np.uint8)
            filtered = np.empty(size * 3 + 1, np.uint8)
            sub = np.empty(size * 3, np.uint8)
            for strip in rows:
                for line in strip.reshape(-1, size * 3):
                    np.subtract(line, prior, out=filtered[1:])
                    sub[:3] = line[:3]
                    np.subtract(line[3:], line[:-3], out=sub[3:])
                    # Choose simple reversible filters, retaining exact linear data.
                    if np.abs(sub.view(np.int8).astype(np.int16)).sum() < np.abs(
                            filtered[1:].view(np.int8).astype(np.int16)).sum():
                        filtered[0] = 1
                        filtered[1:] = sub
                    else:
                        filtered[0] = 2
                    payload = encoder.compress(filtered)
                    if payload:
                        chunk(b"IDAT", payload)
                    prior[:] = line
            payload = encoder.flush()
            if payload:
                chunk(b"IDAT", payload)
            chunk(b"IEND", b"")
        temp.replace(path)
    finally:
        if temp.exists():
            temp.unlink()


if __name__ == "__main__":
    parser = ArgumentParser(description=__doc__)
    parser.add_argument("--size", type=int, default=SIZE)
    parser.add_argument("--previous", action="store_true", help="omit only 12K-native bands")
    parser.add_argument("--legacy", action="store_true", help="omit new bands for reproducible A/B")
    parser.add_argument("--output", type=Path, default=Path(__file__).resolve().parents[1]
                        / "gameplay" / "surface_microdetail.png")
    args = parser.parse_args()
    if args.size <= 0:
        parser.error("--size must be positive")
    args.output.parent.mkdir(parents=True, exist_ok=True)
    write_png(args.output, args.size, strips(args.size, args.legacy, args.previous))
    print(args.output.name, (args.size, args.size, 3), args.output.stat().st_size)
