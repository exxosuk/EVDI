#!/usr/bin/env python3
# EVDI by EXXOS, exxosforum.co.uk - Copyright (C) 2026 EXXOS. GPLv3 with additional terms, see ADDITIONAL_TERMS.md
"""build.py - builds EVDI.PRG from src/. Run by hand: python3 tools/build.py [--diag|--falcon|--gfx] [path to vasmm68k_mot]
--diag makes EVDIDIAG.PRG instead: the same with src/diag.s, which shows on the screen where the program is.
--falcon makes EVDIFALC.PRG instead: for the Falcon, with the drivers for 256 colours and true colour.
--orig makes EVDIORIG.PRG, only for tests: the Falcon's program with all quick ways switched off, so that everything is drawn by the original's routines.
--gfx makes EVDIGFX.PRG instead: with the DRAFT for graphics cards in 256 colours (src/gfx.s, see GFXCARD.md). For testers only.
(src/diag.s and src/gfx.s are not in the public copy, so --diag and --gfx do not work there.)
Needs Python 3 and vasm (Motorola syntax, http://sun.hasenbraten.de/vasm). Reads src/ and VERSION.
Writes build/EVDI.PRG, build/EVDI.LST (listing), build/BUILD.LOG and the include files it makes itself:
  build/gen/drivers.inc     the six drivers from src/drivers as data, addresses included
  build/gen/lb_table.inc    (Falcon) where the length of a screen line is in an instruction
  build/gen/linea_table.inc where the Line-A addresses are. The whole program is assembled for two different Line-A
                            bases; the words that differ (always by exactly the difference) are the ones to fit."""
import hashlib, os, re, struct, subprocess, sys
R = os.path.dirname(os.path.dirname(os.path.abspath(__file__))); os.chdir(R)
DIAG, GFX, FALCON, ORIG = [o in sys.argv for o in ('--diag', '--gfx', '--falcon', '--orig')]; sys.argv = [a for a in sys.argv if a not in ('--diag', '--gfx', '--falcon', '--orig')]; FALCON = FALCON or ORIG
NAME = 'EVDIORIG' if ORIG else 'EVDIDIAG' if DIAG else 'EVDIGFX' if GFX else 'EVDIFALC' if FALCON else 'EVDI'
V = sys.argv[1] if len(sys.argv) > 1 else os.environ.get('VASM', 'vasmm68k_mot')
LOCAL = '../general/tools/vasm/built-ubuntu24.04/vasmm68k_mot'
if len(sys.argv) < 2 and 'VASM' not in os.environ and os.path.exists(LOCAL): V = LOCAL
GEN = 'build/gen'; os.makedirs(GEN, exist_ok=True)
VERSION = open('VERSION').read().strip()
BASE, BASE2 = 0x2070, 0x3180
DRIVERS = ['mfa2', 'mfa4', 'mfa16', 'off002', 'off004ip', 'off016ip'] + (['gfx256', 'off256pk'] if GFX else []) + (['mfa256', 'mfa32k', 'off256ip', 'off32kfl'] if FALCON else [])
OPT = ['-m68000', '-no-opt', '-noesc', '-nosym', '-quiet', '-I', 'src/include', '-I', 'src', '-I', GEN] + (['-DDIAG=1'] if DIAG else []) + (['-DGFX=1', '-DDEEP=1'] if GFX else []) + (['-DFALCON=1', '-DDEEP=1'] if FALCON else []) + (['-DDEEPALL=1'] if ORIG else [])
log = []

def vasm(src, out, base, *more):
    c = [V, '-Ftos', '-tos-flags=7'] + OPT + ['-DLA_BASE=%d' % base] + list(more) + ['-o', out, src]
    r = subprocess.run(c, capture_output=True, text=True)
    t = '\n'.join(l for l in (r.stdout + r.stderr).split('\n') if l.strip())
    if r.returncode: sys.exit('vasm failed on %s\n%s' % (src, t[-6000:]))
    return t

def prg(path):
    b = open(path, 'rb').read(); m, t, d, bs, sy = struct.unpack('>HIIII', b[:18]); assert m == 0x601a
    img = b[28:28+t+d]; r = b[28+t+d+sy:]; rel = []
    o = struct.unpack('>I', r[:4])[0]
    if o:
        rel.append(o); i = 4
        while r[i]:
            if r[i] == 1: o += 254
            else: o += r[i]; rel.append(o)
            i += 1
    return img, rel, t, d, bs

def drivers(base):
    out = ['; made by tools/build.py - do not edit']
    for n in DRIVERS:
        vasm('src/drivers/%s.s' % n, GEN + '/%s.prg' % n, base, '-w')
        img, rel, t, d, bs = prg(GEN + '/%s.prg' % n)
        if len(img) & 1: img += b'\0'
        out += [' cnop 0,16', 'drv_%s:' % n]; rs = set(rel); i = 0; run = []
        def flush():
            for k in range(0, len(run), 16): out.append(' dc.w ' + ','.join('$%04x' % x for x in run[k:k+16]))
            run.clear()
        while i < len(img):
            if i in rs: flush(); out.append(' dc.l drv_%s+%d' % (n, struct.unpack('>I', img[i:i+4])[0])); i += 4
            else: run.append(struct.unpack('>H', img[i:i+2])[0]); i += 2
        flush(); out.append(' ds.b %d,0' % ((bs + 1) & ~1))
        if base == BASE: log.append('driver %-9s text %6d data %4d bss %3d  %4d addresses' % (n, t, d, bs, len(rel)))
    open(GEN + '/drivers.inc', 'w').write('\n'.join(out) + '\n')

def table(offs):
    out, last = [], 0
    for o in offs:
        dist = o - last
        while dist > 65534: out.append(1); dist -= 65534
        assert dist > 1 or not out; out.append(dist); last = o
    return out + [0]

# The Falcon's screens have lines of any length; the loops of the quick routines have it in their instructions (LB). The whole program is assembled for two different lengths, and every word that
# differs is one to set when the screen is opened (lb_setup in deep.s): a list of three words each: distance as in the table of the Line-A addresses, how many lines, how many bytes besides.
def lb_table():
    t = []
    if FALCON:
        L1, L2 = 160, 176; open(GEN + '/lb_table.inc', 'w').write(' even\nlb_table:\n dc.w 0\n')
        vasm('src/evdi.s', GEN + '/l1.prg', BASE, '-DLB=%d' % L1); vasm('src/evdi.s', GEN + '/l2.prg', BASE, '-DLB=%d' % L2)
        (a, ra, ta, *_), (b, rb, *_) = prg(GEN + '/l1.prg'), prg(GEN + '/l2.prg'); assert len(a) == len(b) and ra == rb, 'the line length changes the layout'
        S = lambda x, i: struct.unpack('>h', x[i:i+2])[0]; last = 0
        for i in range(0, len(a), 2):
            if a[i:i+2] == b[i:i+2]: continue
            assert i < ta, 'line length outside of the program text'
            m, k = divmod(S(b, i) - S(a, i), L2 - L1); assert k == 0 and -16 <= m <= 16, 'line length at %x: %d' % (i, S(a, i))
            while i - last > 65534: t += [1, 0, 0]; last += 65534      # (nothing to set so far on)
            assert i - last > 1; t += [i - last, m & 0xffff, (S(a, i) - m * L1) & 0xffff]; last = i
        log.append('line lengths in instructions: %d' % (len(t) // 3))
    with open(GEN + '/lb_table.inc', 'w') as f:
        f.write('; made by tools/build.py - do not edit\n even\nlb_table:\n')
        for k in range(0, len(t), 12): f.write(' dc.w ' + ','.join(str(w) for w in t[k:k+12]) + '\n')
        f.write(' dc.w 0\n')

def write_table(words):
    with open(GEN + '/linea_table.inc', 'w') as f:
        f.write('; made by tools/build.py - do not edit\n even\nlinea_table:\n')
        for k in range(0, len(words), 16): f.write(' dc.w ' + ','.join(str(w) for w in words[k:k+16]) + '\n')

# The addresses in the program, for moveup.s: coded as TOS has them behind the program (a long, then a byte for each distance, 1 for 254 more, 0 at the end).
def write_reloc(rel):
    c = []; o = rel[0]
    for r in rel[1:]:
        while r - o > 254: c.append(1); o += 254
        assert r - o > 1; c.append(r - o); o = r
    c.append(0)
    with open(GEN + '/reloc_table.inc', 'w') as f:
        f.write('; made by tools/build.py - do not edit\n cnop 0,4\nreloc_table:\n dc.l %d\n' % rel[0])
        for k in range(0, len(c), 24): f.write(' dc.b ' + ','.join(str(x) for x in c[k:k+24]) + '\n')
        f.write(' even\n')
    return len(c) + 4

open(GEN + '/version.inc', 'w').write("EVDI_VERSION_STR macro\n dc.b '%s'\n endm\n" % VERSION)
write_reloc([0]); write_table([0]); drivers(BASE); lb_table(); vasm('src/evdi.s', GEN + '/b1.prg', BASE); REL = prg(GEN + '/b1.prg')[1]
log.append('addresses in the program: %d, list for moveup.s %d bytes' % (len(REL), write_reloc(REL))); drivers(BASE2); vasm('src/evdi.s', GEN + '/b2.prg', BASE2)
drivers(BASE); vasm('src/evdi.s', GEN + '/b1.prg', BASE)
(a, ra, *_), (b, rb, *_) = prg(GEN + '/b1.prg'), prg(GEN + '/b2.prg')
assert len(a) == len(b) and ra == rb, 'the two builds differ in layout'
offs = [i for i in range(0, len(a), 2) if a[i:i+2] != b[i:i+2]]
bad = [i for i in offs if (struct.unpack('>H', b[i:i+2])[0] - struct.unpack('>H', a[i:i+2])[0]) & 0xffff != BASE2 - BASE]
assert not bad, 'differences that are not Line-A addresses at ' + str(bad[:5])
TABLE = table(offs); write_table(TABLE)
w = vasm('src/evdi.s', 'build/' + NAME + '.PRG', BASE, '-L', 'build/' + NAME + '.LST')
c, rc, t, d, bs = prg('build/' + NAME + '.PRG')
# the table is the last thing before the BSS: only addresses pointing behind it may have moved, by its length
packed = struct.pack('>%dH' % len(TABLE), *TABLE)
at = [k for k in range(len(a) - 2, len(a) - 18, -2) if c[k:k+len(packed)] == packed]; assert at, 'the table is not at the end'
at = at[0]      # (up to 14 bytes of padding can follow it: the BSS starts on 16 bytes)
grow = len(c) - len(a); x, y = bytearray(a), bytearray(c[:len(a)]); assert rc == ra == REL, 'the list of addresses is not right any more'
for i in ra:
    p, q = struct.unpack('>I', x[i:i+4])[0], struct.unpack('>I', y[i:i+4])[0]
    assert q - p == (grow if p >= at else 0) or p == q, 'address at %d' % i
    x[i:i+4] = y[i:i+4] = bytes(4)
assert x[:at] == y[:at], 'the table moved something'
b = open('build/' + NAME + '.PRG', 'rb').read()
log += ['Line-A addresses: %d' % len(offs), NAME + '.PRG %s: %d bytes, text %d data %d bss %d, md5 %s'
        % (VERSION, len(b), t, d, bs, hashlib.md5(b).hexdigest())]
if w: log.append('assembler messages:\n' + w)
open('build/' + ('ORIG' if ORIG else 'DIAG' if DIAG else 'GFX' if GFX else 'FALCON' if FALCON else 'BUILD') + '.LOG', 'w').write('\n'.join(log) + '\n'); print('\n'.join(log)[-3500:])
