"""Check the bank and sequence evidence independently of rendered similarity."""
from collections import Counter
from pathlib import Path
import os
import sys
import zlib

sys.path.insert(0, '.')
from re2_bgm import parse_bgm_footer, parse_sequence, parse_standard_vab


def source(name):
    data = (root / (name + '.BGM')).read_bytes()
    f = parse_bgm_footer(data)
    bank = parse_standard_vab(data, f['vh_off'], f['vb_off'], f['footer'])
    vb = f['vb_off']
    waves = []
    for units in bank['sizes']:
        waves.append(data[vb:vb+units*8])
        vb += units*8
    offsets = f['seq_offsets'] + [f['vh_off']]
    blocks = [data[i:j] for i, j in zip(offsets, offsets[1:])]
    events = [parse_sequence(data, i, j) for i, j in zip(offsets, offsets[1:])]
    active = sorted({t['prog'] for t in bank['tones']})
    tones = {}
    for t in bank['tones']:
        pos = f['vh_off'] + 0x820 + (active.index(t['prog'])*16 + t['slot'])*32
        tones[t['prog'], t['slot']] = (data[pos:pos+32], waves[t['vag']])
    return blocks, events, tones


def verify_bank(first, second, shift, differences):
    a, b = sources[first][2], sources[second][2]
    changed = set()
    for (prog, slot), (tone, wave) in a.items():
        other, sample = b[prog+shift, slot]
        assert sample == wave
        changed.update(i for i in range(32) if tone[i] != other[i])
    assert changed == differences
    print(first, second, len(a), 'matching wave/slot pairs, differing tone offsets', sorted(changed))


def attacks(seq):
    return Counter((t / seq['res'], note, velocity)
                   for t, kind, _, note, velocity in seq['events'] if kind == 'on')


if __name__ == '__main__':
    root = Path(os.environ['RE2PLAY_TEST_BGM_DIR'])
    sources = {p.stem: source(p.stem) for p in root.glob('*.BGM')}
    initial = sources['SUB_00'][1][0]
    assert {(c, b) for _, k, c, a, b in initial['events'] if k == 'cc' and a == 0} == {(c, 5) for c in range(6)}
    assert {a for _, k, _, a, _ in initial['events'] if k == 'pc'} == set(range(5, 11))
    assert {a for _, k, _, a, _ in sources['MAIN01'][1][0]['events'] if k == 'pc'} == set(range(4))
    assert {p for p, _ in sources['MAIN01'][2]} == set(range(4)) | set(range(5, 11))
    assert not attacks(sources['SUB_00'][1][1])
    assert (initial['loop_start'], initial['loop_end']) == (389, 1541)
    for a, b in [('SUB_1D', 'SUB_36'), ('SUB_1B', 'MAIN0F'), ('SUB_30', 'MAIN12'), ('SUB_07', 'MAIN16')]:
        assert sources[a][0][0] == sources[b][0][0]
    verify_bank('SUB_1D', 'SUB_36', 3, {20, 22})
    verify_bank('SUB_1B', 'MAIN0F', 0, set())
    verify_bank('SUB_1B', 'SUB_16', 0, {22})
    verify_bank('SUB_37', 'SUB_16', 0, {0, 22})
    short = attacks(sources['SUB_3E'][1][0])
    assert sum(short.values()) == 27 and not (short - attacks(sources['SUB_0E'][1][0]))
    # PSF payload search is for identical sequence bytes only.
    for path in sorted(Path('psx_ost').rglob('*.psf*')):
        psf = path.read_bytes()
        payload = zlib.decompress(psf[16+int.from_bytes(psf[4:8], 'little'):])
        for name, (blocks, _, _) in sources.items():
            if name.startswith('SUB_'):
                for i, block in enumerate(blocks, 1):
                    if len(block) >= 32 and block in payload:
                        print(name, i, path.name)
