"""Local corpus study. Run from the RE2PLAY root. No audio files are written."""
import csv
import os
from pathlib import Path
import re
import subprocess
import sys
import tempfile

import numpy as np

sys.path[:0] = ['.', 'tests']
import re2_bgm
from test_re2_audio import chroma_energy_profile


def parse(path):
    data = path.read_bytes()
    footer = re2_bgm.parse_bgm_footer(data)
    bank = re2_bgm.parse_standard_vab(data, footer['vh_off'], footer['vb_off'], footer['footer'])
    offsets = footer['seq_offsets'] + [footer['vh_off']]
    seqs = [re2_bgm.parse_sequence(data, start, end) for start, end in zip(offsets, offsets[1:])]
    return seqs, {tone['prog'] for tone in bank['tones']}


def programs(seq):
    state, notes = {}, []
    for _, kind, channel, a, _ in seq['events']:
        if kind == 'pc':
            state[channel] = a
        elif kind == 'on':
            notes.append(state.get(channel, 0))
    return notes


def features(signal, rate):
    # 100 ms steps. Average adjacent samples before reducing to 11,025 Hz.
    stride = rate // 11025
    y = signal[:len(signal) // stride * stride].reshape(-1, stride).mean(axis=1)
    w = 2048
    t = np.round(np.arange(len(y) / 1102.5) * 1102.5).astype(int)
    frames = np.lib.stride_tricks.sliding_window_view(np.pad(y, (0, w)), w)[t]
    a = abs(np.fft.rfft(frames * np.hanning(w)))[:, 5:805]
    z = np.hstack([a[:, :240].reshape(len(t), 120, 2).sum(2),
                   a[:, 240:].reshape(len(t), 40, 14).sum(2)]) ** .5
    z -= z.mean(1, keepdims=True)
    return (z / np.maximum(np.linalg.norm(z, axis=1, keepdims=True), 1)).astype('f')


def chroma(signal, rate):
    if rate != 44100:
        signal = np.interp(np.arange(0, len(signal), rate / 44100), np.arange(len(signal)), signal)
    x = chroma_energy_profile(signal)
    x -= x.mean(1, keepdims=True)
    return x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-12)


def similarity(x, y, lag=2):
    y = y[lag:]
    n = min(len(x), len(y))
    keep = x[:n].any(1) & y[:n].any(1)
    if keep.any():
        return round(float((x[:n][keep] * y[:n][keep]).sum(1).mean()), 4)


def measure(x, y):
    # Inspect up to 60 seconds and penalize static or very short matches.
    n = min(len(x), len(y), 600)
    if n < 8:
        return (-1, 0, 0, None)
    p = x[:n]
    q = np.pad(y[:n + 15], ((5, 15), (0, 0)))
    frames = np.lib.stride_tricks.sliding_window_view(q, n, axis=0)[:21].transpose(0, 2, 1)
    aligned = np.einsum('ij,kij->ki', p, frames)
    cosine = aligned.mean(1)
    contrast = cosine - frames.mean(1) @ p.mean(0)
    score = (cosine + contrast) * min(1, np.sqrt(n / 40))
    j = score.argmax()
    lag = int(j) - 5
    m = min(len(x), len(y) - lag)
    tail = (x[600:m] * y[600+lag:m+lag]).sum(1).mean() if m >= 640 else None
    return (float(score[j]), float(cosine[j]), lag, tail)


def render(tool, path, *args):
    channels, rate = 2, 44100
    if path.suffix == '.SAP':
        with path.open('rb') as stream:
            header = stream.read(36)
        channels = int.from_bytes(header[30:32], 'little')
        rate = int.from_bytes(header[32:36], 'little')
    pcm = subprocess.check_output([tool, path, *args])
    return np.frombuffer(pcm, '<i2').reshape(-1, channels).mean(1), rate


def audit(tool, root, output):
    os.environ['RE2PLAY_STUDY_PITCH'] = '0'
    manifest = Path('Sources/RE2PLAY/SUBEvidence.swift').read_text()
    links = dict(re.findall(r'"(SUB_.._\d+)": "((?:SUB|MAIN)..)"', manifest))
    sources = {f.stem: parse(f) for f in sorted(root.glob('*.BGM'))}
    refs, pitches = {}, {}
    for path in sorted(root.glob('*.SAP')):
        audio = render(tool, path)
        refs[path.stem] = features(*audio)
        pitches[path.stem] = chroma(*audio)
    assert len(sources) == 116 and len(refs) == 118, 'Expected the complete clean collection'
    with (output / 'sub-sequences.csv').open('w') as fh:
        rows = csv.writer(fh, lineterminator="\n")
        rows.writerow('file,sequence,notes,missing,old_default,best_sap,score,cosine,lag_ms,tail_cosine,runner_up,runner_score,study_sap,numeric_chroma,study_chroma'.split(','))
        for name, (seqs, bank) in sources.items():
            if not name.startswith('SUB_'):
                continue
            primary = max(range(len(seqs)), key=lambda i: len(seqs[i]['events']))
            for i, seq in enumerate(seqs):
                notes = programs(seq)
                if not notes:
                    continue
                link = links.get(f'{name}_{i}')
                donor = [root / 'MAIN01.BGM'] if name == 'SUB_00' else []
                audio = render(tool, root / (name + '.BGM'), str(i), *donor)
                x, c = features(*audio), chroma(*audio)
                ranked = sorted([(measure(x, y), k) for k, y in refs.items()], reverse=True)
                (score, cosine, lag, tail), best = ranked[0]
                old = name.replace('_', '')
                rows.writerow([name, i+1, len(notes), sum(p not in bank for p in notes), i == primary,
                               best, round(score, 4), round(cosine, 4), lag*100,
                               round(float(tail), 4) if tail is not None else None,
                               ranked[1][1], round(ranked[1][0][0], 4), link,
                               similarity(c, pitches[old]) if old in pitches else None,
                               similarity(c, pitches[link]) if link else None])
                fh.flush()
    with (output / 'sub00-banks.csv').open('w') as fh:
        rows = csv.writer(fh, lineterminator="\n")
        rows.writerow(['bank', 'cosine', 'lag_ms', 'intro', 'loop1', 'loop2', 'loop5', 'loop9'])
        required = set(programs(sources['SUB_00'][0][0]))
        for name, (_, bank) in sources.items():
            if not required <= bank:
                continue
            audio = render(tool, root / 'SUB_00.BGM', '0', root / (name + '.BGM'))
            _, cosine, lag, _ = measure(features(*audio), refs['SUB00'])
            x, y = chroma(*audio), pitches['SUB00']
            rows.writerow([name, round(cosine, 4), lag*100, similarity(x[:40], y[:40], 0),
                           *[similarity(x[40:160], y[40+j*120:160+j*120], 0) for j in (0, 1, 4, 8)]])


if __name__ == '__main__':
    out = Path(sys.argv[1])
    out.mkdir(parents=True, exist_ok=False)
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp) / 'sub-audit'
        modules = ['BGMParser', 'RE2BGMSynthesizer', 'RE2VABDecoder', 'RE2SAPDecoder']
        subprocess.run(['swiftc', '-O', *[f'Sources/RE2PLAY/{m}.swift' for m in modules],
                        'tests/sub-study/main.swift', '-o', exe], check=True)
        audit(exe, Path(os.environ['RE2PLAY_TEST_BGM_DIR']), out)
