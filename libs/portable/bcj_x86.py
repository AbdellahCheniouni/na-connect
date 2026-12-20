"""x86 BCJ filter, a port of liblzma's simple/x86.c (public domain), used to make executable code
compress better. encode() is used when packing; the Rust decoder in libs/portable does the inverse."""
import re

_ALLOWED = (True, True, True, False, True, False, False, False)
_BITNUM = (0, 1, 2, 2, 3, 3, 3, 3)
_E8E9 = re.compile(rb'[\xe8\xe9]')


def _msb(b):
    return b == 0x00 or b == 0xFF


def _run(data, encoding):
    buf = bytearray(data)
    n = len(buf)
    if n <= 4:
        return bytes(buf)
    limit = n - 4
    prev_pos = -1          # (size_t)-1 in C; arithmetic below is done modulo 2**64
    prev_mask = 0
    i = 0
    M = (1 << 64) - 1
    while True:
        m = _E8E9.search(buf, i, limit)
        if not m:
            break
        i = m.start()
        pp = (i - prev_pos) & M
        if pp > 3:
            prev_mask = 0
        else:
            prev_mask = (prev_mask << (pp - 1)) & 7
            if prev_mask != 0:
                b = buf[i + 4 - _BITNUM[prev_mask]]
                if (not _ALLOWED[prev_mask]) or _msb(b):
                    prev_pos = i
                    prev_mask = ((prev_mask << 1) | 1) & 0xFFFFFFFF
                    i += 1
                    continue
        prev_pos = i
        if _msb(buf[i + 4]):
            src = buf[i + 1] | (buf[i + 2] << 8) | (buf[i + 3] << 16) | (buf[i + 4] << 24)
            while True:
                if encoding:
                    dest = (src + i + 5) & 0xFFFFFFFF
                else:
                    dest = (src - (i + 5)) & 0xFFFFFFFF
                if prev_mask == 0:
                    break
                j = _BITNUM[prev_mask] * 8
                b = (dest >> (24 - j)) & 0xFF
                if not _msb(b):
                    break
                src = dest ^ ((1 << (32 - j)) - 1)
            dest &= 0x01FFFFFF
            dest |= (0 - (dest & 0x01000000)) & 0xFFFFFFFF
            buf[i + 1] = dest & 0xFF
            buf[i + 2] = (dest >> 8) & 0xFF
            buf[i + 3] = (dest >> 16) & 0xFF
            buf[i + 4] = (dest >> 24) & 0xFF
            i += 5            # the C loop does i += 4 and then ++i
        else:
            prev_mask = ((prev_mask << 1) | 1) & 0xFFFFFFFF
            i += 1
    return bytes(buf)


def encode(data):
    return _run(data, True)


def decode(data):
    return _run(data, False)
