"""RE2 PC .BGM renderer research harness.

Goal: extract embedded pBAV samples (raw PSX SPU ADPCM) and synthesize the
pQES sequence into clean PCM. Build/test incrementally; no claims until
verified against the Secure Place reference.
"""
import struct
import os

# ---- PSX SPU ADPCM decoder (matches RE2VABDecoder.swift) -------------------
POS = [0, 60, 115, 98, 122]
NEG = [0, 0, -52, -55, -60]


def decode_spu_waveform(data):
    """Decode SPU ADPCM and return (pcm_samples, loop_start, loop_end, is_looping)."""
    out = []
    prev = 0
    older = 0
    off = 0
    n = len(data)
    loop_start = 0
    loop_end = 0
    is_looping = False
    has_loop_start = False
    while off + 16 <= n:
        h = data[off]
        shift = h & 0x0F
        filt = (h >> 4) & 0x7
        if filt > 4 or shift > 12:
            break
        flags = data[off + 1]
        if (flags & 4) and not has_loop_start:
            loop_start = len(out)
            has_loop_start = True
        p = POS[filt]
        ng = NEG[filt]
        for i in range(2, 16):  # byte 1 holds loop/end flags, never samples
            b = data[off + i]
            for nib in (b & 0x0F, (b >> 4) & 0x0F):
                s = nib if nib < 8 else nib - 16
                res = (s << 12) >> shift
                pred = (prev * p + older * ng + 32) >> 6
                sample = res + pred
                sample = max(-32768, min(32767, sample))
                out.append(sample)
                older = prev
                prev = sample
        if flags & 1:
            loop_end = len(out)
            is_looping = bool(flags & 2)
            break
        off += 16
    if not has_loop_start:
        loop_start = 0
    if loop_end == 0:
        loop_end = len(out)
    return out, loop_start, loop_end, is_looping


def decode_spu(data):
    return decode_spu_waveform(data)[0]


def spu_frame_valid(byte):
    shift = byte & 0x0F
    filt = (byte >> 4) & 0x7
    return filt <= 4 and shift <= 12


def decode_spu_resync(data, max_skip=64):
    """Diagnostic-only resync decoder.

    This deliberately is not used by the normal renderer: scanning for a
    plausible header can turn a mislocated physical stream into non-silent
    garbage that looks like successful decoding.
    """
    out = []
    prev = 0
    older = 0
    off = 0
    n = len(data)
    silent_run = False
    while off + 16 <= n:
        h = data[off]
        shift = h & 0x0F
        filt = (h >> 4) & 0x7
        if filt > 4 or shift > 12:
            # search forward for next valid frame header
            found = -1
            for k in range(1, max_skip + 1):
                if off + k + 16 <= n and spu_frame_valid(data[off + k]):
                    found = k
                    break
            if found < 0:
                break
            # fill the skipped frames with silence (28 samples each)
            for _ in range(found // 16):
                out.extend([0] * 28)
            off += found
            prev = 0
            older = 0
            continue
        flags = data[off + 1]
        if flags & 1:
            # end flag: emit remaining? we just stop this frame decode normally
            pass
        p = POS[filt]
        ng = NEG[filt]
        for i in range(2, 16):  # byte 1 holds loop/end flags, never samples
            b = data[off + i]
            for nib in (b & 0x0F, (b >> 4) & 0x0F):
                s = nib if nib < 8 else nib - 16
                res = (s << 12) >> shift
                pred = (prev * p + older * ng + 32) >> 6
                sample = res + pred
                if sample > 32767:
                    sample = 32767
                elif sample < -32768:
                    sample = -32768
                out.append(sample)
                older = prev
                prev = sample
        off += 16
    return out


def unpack_sectors(data, start, end, sector=2352, prefix=28, payload=2048, suffix=4):
    """Return concatenated SPU payload bytes from 2352-byte sector records.

    Each sector carries 128 SPU frames = 2048 bytes of real audio after a
    28-byte prefix (the remaining 272 bytes + 4-byte tail are non-audio).
    """
    raw = bytearray()
    off = start
    while off + sector <= end:
        raw += data[off + prefix: off + prefix + payload]
        off += sector
    return bytes(raw)


# ---- container parsing ------------------------------------------------------
def find_magic(data, magic):
    out = []
    m = magic if isinstance(magic, (bytes, bytearray)) else magic.encode()
    i = 0
    while i + len(m) <= len(data):
        if data[i:i + len(m)] == m:
            out.append(i)
        i += 1
    return out


def parse_vab_header(data, off):
    def u16(o):
        return struct.unpack_from('<H', data, o)[0]
    def u32(o):
        return struct.unpack_from('<I', data, o)[0]
    version = u32(off + 4)
    bank_id = u32(off + 8)
    filesize = u32(off + 12)
    prog = u16(off + 18)
    tone = u16(off + 20)
    wf = u16(off + 22)
    mvol = data[off + 24]
    mpan = data[off + 25]
    return dict(off=off, version=version, bank_id=bank_id, filesize=filesize,
                prog=prog, tone=tone, wf=wf, mvol=mvol, mpan=mpan)


def parse_sequence(data, off, end):
    """Parse one pQES sequence. Returns header info + events list."""
    def u16(o):
        return struct.unpack_from('>H', data, o)[0]
    version = struct.unpack_from('>I', data, off + 4)[0]
    res = u16(off + 8)
    tempo = (data[off + 10] << 16) | (data[off + 11] << 8) | data[off + 12]
    num = data[off + 13]
    denom = data[off + 14]
    pos = off + 15
    last = None
    tick = 0
    events = []
    loop_start = None
    loop_end = None
    end_off = pos
    diverged = False
    while pos < min(end, len(data)):
        delta = 0
        gc = 0
        while pos < len(data):
            b = data[pos]
            pos += 1
            delta = (delta << 7) | (b & 0x7F)
            gc += 1
            if gc > 6 or delta > 0xFFFFFF:
                diverged = True
                break
            if b & 0x80 == 0:
                break
        if diverged:
            break
        tick += delta
        if pos >= min(end, len(data)):
            break
        b = data[pos]
        if b >= 0x80:
            status = b
            last = b
            pos += 1
        else:
            if last is None:
                break
            status = last
        top = status & 0xF0
        ch = status & 0x0F

        def rb():
            nonlocal pos
            v = data[pos]
            pos += 1
            return v
        if top == 0x90:
            note = rb(); vel = rb()
            if vel > 0:
                events.append((tick, 'on', ch, note, vel))
            else:
                events.append((tick, 'off', ch, note, 0))
        elif top == 0x80:
            note = rb(); vel = rb()
            events.append((tick, 'off', ch, note, vel))
        elif top == 0xB0:
            cc = rb(); val = rb()
            if cc == 99:
                if val == 20:
                    loop_start = tick
                elif val == 30:
                    loop_end = tick
            events.append((tick, 'cc', ch, cc, val))
        elif top == 0xC0:
            events.append((tick, 'pc', ch, rb(), 0))
        elif top == 0xD0:
            events.append((tick, 'at', ch, rb(), 0))
        elif top == 0xE0:
            l = rb(); h = rb()
            events.append((tick, 'pb', ch, h * 128 + l, 0))
        elif top == 0xF0:
            if status == 0xFF:
                mt = rb(); ml = rb()
                pos += ml
                if mt == 0x2F:
                    end_off = pos
                    break
            else:
                l = rb()
                pos += l
        else:
            break
    return dict(off=off, version=version, res=res, tempo=tempo, num=num,
                denom=denom, events=events, loop_start=loop_start,
                loop_end=loop_end, total_ticks=tick, end_off=end_off)


# ---- locators ---------------------------------------------------------------
def locate_size_vector(data, pBAV, wf, search_max=0x8000):
    """Signature [0, nonzero*wf, 0] for wf+1 entries; prefer one whose
    sum*8 matches filesize-0x1020 budget."""
    def u16(o):
        return struct.unpack_from('<H', data, o)[0]
    cands = []
    end = min(len(data), pBAV + search_max)
    for o in range(pBAV + 0x40, end - 2 * (wf + 2), 2):
        if u16(o) != 0:
            continue
        ok = True
        for k in range(1, wf + 1):
            v = u16(o + 2 * k)
            if v == 0 or v >= 0x8000:
                ok = False
                break
        if not ok:
            continue
        if o + 2 * (wf + 1) < len(data) and u16(o + 2 * (wf + 1)) != 0:
            continue
        s = sum(u16(o + 2 * k) for k in range(wf + 1))
        cands.append((o, s))
    return cands


def locate_tone_table(data, pBAV, tone, wf, search_max=0x8000):
    def u16(o):
        return struct.unpack_from('<H', data, o)[0]
    def tk(b):
        c = data[b + 4]; kmin = data[b + 6]; kmax = data[b + 7]
        v = u16(b + 22) & 0x7FFF
        return 0 <= c <= 127 and 0 <= kmin <= kmax <= 127 and 1 <= v <= wf
    best = None
    best_cnt = -1
    end = min(len(data), pBAV + search_max)
    for o in range(pBAV + 0x20, end - 32 * tone, 16):
        cnt = sum(1 for t in range(tone) if tk(o + 32 * t))
        if cnt > best_cnt:
            best_cnt = cnt
            best = o
    return best, best_cnt


def parse_tones(data, toff, tone):
    """Parse tone attribute records (32 bytes each, flat)."""
    def u16(o):
        return struct.unpack_from('<H', data, o)[0]
    tones = []
    for t in range(tone):
        b = toff + 32 * t
        center = data[b + 4]
        shift = data[b + 5]
        kmin = data[b + 6]
        kmax = data[b + 7]
        adsr1 = u16(b + 16)
        adsr2 = u16(b + 18)
        prog = u16(b + 20)
        vag = u16(b + 22) & 0x7FFF
        vol = data[b + 2]
        pan = data[b + 3]
        tones.append(dict(center=center, shift=shift, kmin=kmin, kmax=kmax,
                         adsr1=adsr1, adsr2=adsr2, prog=prog, vag=vag,
                         vol=vol, pan=pan))
    return tones


def parse_bgm_footer(data):
    """Read the indexed PC/PS1 BGM footer when the logical file is intact.

    The last 16 bytes contain absolute file offsets.  MAIN files use
    ``00, VB, VH, SEQ``; SUB files use ``VB, VH, SEQ1, SEQ0``.  A raw-image
    slice will normally fail the magic checks below, which is intentional:
    callers must not silently treat a bad sector extraction as a BGM file.
    """
    if len(data) < 16:
        return None
    footer = len(data) - 16
    words = struct.unpack_from('<4I', data, footer)
    if words[0] == 0:
        kind = 'main'
        vb_off, vh_off, seq_offsets = words[1], words[2], [words[3]]
    else:
        kind = 'sub'
        vb_off, vh_off, seq_offsets = words[0], words[1], [words[3], words[2]]

    if not (0 <= vh_off < vb_off <= footer):
        return None
    if data[vh_off:vh_off + 4] != b'pBAV':
        return None
    if any(not (0 <= off < vh_off) or data[off:off + 4] != b'pQES'
           for off in seq_offsets):
        return None
    return dict(kind=kind, footer=footer, vb_off=vb_off,
                vh_off=vh_off, seq_offsets=seq_offsets)


def parse_standard_vab(data, vh_off, vb_off, footer=None):
    """Parse the contiguous VH/VB representation referenced by a BGM footer.

    This is the standard VAB layout: 128 program records, 16 32-byte tone
    records per program, then a 256-entry 8-byte-unit waveform-size table.
    The PC BGM files in the raw image use this layout; the previously observed
    sector-like records came from a bad extraction of that image.
    """
    header = parse_vab_header(data, vh_off)
    tone_base = vh_off + 0x820
    tone_end = tone_base + header['prog'] * 16 * 32
    if tone_end + 512 > vb_off:
        raise ValueError('VAB metadata extends past VB offset')

    # ProgAtr is a fixed 128-entry table.  The tone table is *not* indexed by
    # raw program ID: it contains one 0x200-byte block for each program with a
    # nonzero tone count, in ascending program-ID order.  A hole in ProgAtr
    # therefore shifts every later tone block; using p*0x200 assigns the wrong
    # samples to later sequence program changes.
    programs = []
    for p in range(128):
        base = vh_off + 0x20 + p * 16
        programs.append(dict(index=p, num_tones=data[base], vol=data[base + 1],
                             priority=data[base + 2], mode=data[base + 3],
                             pan=data[base + 4]))

    tones = []
    active_programs = [p for p in programs if p['num_tones'] > 0]
    if len(active_programs) != header['prog']:
        raise ValueError('VAB program count does not match active program table')
    for block_index, program in enumerate(active_programs):
        count = min(program['num_tones'], 16)
        for i in range(16):
            base = tone_base + (block_index * 16 + i) * 32
            tone = dict(center=data[base + 4], shift=data[base + 5],
                        kmin=data[base + 6], kmax=data[base + 7],
                        adsr1=struct.unpack_from('<H', data, base + 16)[0],
                        adsr2=struct.unpack_from('<H', data, base + 18)[0],
                        prog=program['index'],
                        record_prog=struct.unpack_from('<h', data, base + 20)[0],
                        vag=struct.unpack_from('<h', data, base + 22)[0],
                        vol=data[base + 2], pan=data[base + 3],
                        slot=i)
            if i < count:
                tones.append(tone)

    size_off = tone_end
    sizes = [struct.unpack_from('<H', data, size_off + 2 * i)[0]
             for i in range(1 + header['wf'])]
    sample_bytes = sum(sizes) * 8
    vb_end = (len(data) - 16) if footer is None else footer
    if vb_off + sample_bytes > vb_end:
        raise ValueError('VAB waveform table exceeds BGM payload')
    return dict(header=header, programs=programs, tones=tones,
                size_offset=size_off, sizes=sizes, sample_bytes=sample_bytes,
                vb_end=vb_end)


def decode_standard_waveforms(data, vb_off, vab):
    """Decode the VAG blocks addressed by a standard VAB size table."""
    import numpy as np
    waves = {}
    pos = vb_off
    for index, units in enumerate(vab['sizes']):
        size = units * 8
        raw = data[pos:pos + size]
        pos += size
        if not raw:
            continue
        pcm = decode_spu(raw)
        if pcm:
            waves[index] = np.asarray(pcm, dtype=np.float32) / 32768.0
    return waves


def decode_standard_waveforms_info(data, vb_off, vab):
    """Decode VAG blocks returning dict with pcm, loop_start, loop_end, is_looping."""
    import numpy as np
    waves = {}
    pos = vb_off
    for index, units in enumerate(vab['sizes']):
        size = units * 8
        raw = data[pos:pos + size]
        pos += size
        if not raw:
            continue
        pcm, lstart, lend, looping = decode_spu_waveform(raw)
        if pcm:
            waves[index] = {
                'pcm': np.asarray(pcm, dtype=np.float32) / 32768.0,
                'loop_start': lstart,
                'loop_end': lend,
                'is_looping': looping
            }
    return waves
