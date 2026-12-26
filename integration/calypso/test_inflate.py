"""Differential tests with synthetic data only; requires a C++ compiler and zlib."""
import ctypes
import os
from pathlib import Path
import random
import subprocess
import tempfile
import unittest
import zlib

ROOT = Path(__file__).resolve().parents[2]

class InflateTests(unittest.TestCase):
    @classmethod
    def setUpClass(cls):
        cls.temp = tempfile.TemporaryDirectory()
        so = Path(cls.temp.name) / 'inflate.so'
        subprocess.run([os.environ.get('CXX', 'g++'), '-std=c++17', '-O2', '-shared', '-fPIC',
                        str(ROOT/'src/tm_inflate.cpp'), str(ROOT/'src/tm_inflate_fast.cpp'), '-o', str(so)], check=True)
        cls.lib = ctypes.CDLL(str(so))
        for name in ('tm_inflate', 'tm_inflate_fast'):
            f = getattr(cls.lib, name)
            f.argtypes = [ctypes.c_void_p, ctypes.c_uint32, ctypes.c_void_p, ctypes.c_uint32]
            f.restype = ctypes.c_int

    @classmethod
    def tearDownClass(cls):
        cls.temp.cleanup()

    def decode(self, data, expected, overlap=False):
        n = len(expected)
        if overlap:
            # Source is at the end of the output region: expansion can overtake it.
            size = max(n, len(data)) + 128
            buf = ctypes.create_string_buffer(size)
            offset = max(0, n - len(data))
            ctypes.memmove(ctypes.addressof(buf) + offset, data, len(data))
            result = self.lib.tm_inflate(buf, n, ctypes.addressof(buf) + offset, len(data))
        else:
            buf = ctypes.create_string_buffer(max(n, 1))
            src = ctypes.create_string_buffer(data)
            result = self.lib.tm_inflate(buf, n, src, len(data))
        self.assertEqual(result, n)
        self.assertEqual(buf.raw[:n], expected)

    def test_zlib_and_raw_against_zlib(self):
        rng = random.Random(1776)
        cases = [b'', b'A', b'HELLO'*20000, bytes(range(256))*64]
        cases += [rng.randbytes(n) for n in (7, 31, 127, 1024, 8192, 65536)]
        for case in cases:
            for level in (0, 1, 6, 9):
                for window in (15, -15):
                    with self.subTest(length=len(case), level=level, window=window):
                        z = zlib.compressobj(level, zlib.DEFLATED, window)
                        encoded = z.compress(case) + z.flush()
                        self.decode(encoded, case)
                        self.decode(encoded, case, overlap=True)

    def test_small_output_and_truncated_stored_block(self):
        data = zlib.compress(b'HELLO'*100, 0)
        src = ctypes.create_string_buffer(data)
        out = ctypes.create_string_buffer(8)
        self.assertEqual(self.lib.tm_inflate(out, 8, src, len(data)), -1)
        self.assertEqual(self.lib.tm_inflate(out, 8, src, 3), -1)
        self.assertEqual(self.lib.tm_inflate(out, 8, None, 0), -1)

    def test_fast_path_reached(self):
        plain = b'abcdefgh'*1000
        data = zlib.compress(plain)
        src, out = ctypes.create_string_buffer(data), ctypes.create_string_buffer(len(plain))
        self.assertEqual(self.lib.tm_inflate_fast(out, len(plain), src, len(data)), len(plain))
        self.assertEqual(out.raw, plain)

if __name__ == '__main__':
    unittest.main()
