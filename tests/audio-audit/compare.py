"""Run from the project root. Compare Swift PCM to independent local decodes."""
import os
import subprocess
import sys
import tempfile
from pathlib import Path

import numpy as np

sys.path.insert(0, 'tests')
from test_re2_audio import chroma_energy_profile


def decode(path):
    command = ['ffmpeg', '-v', 'error', '-i']
    if path.suffix == '.SAP':
        return subprocess.check_output(command + ['pipe:0', '-f', 's16le', '-'],
                                       input=path.read_bytes()[8:])
    return subprocess.check_output(command + [str(path), '-ac', '2', '-ar', '44100', '-f', 's16le', '-'])


def features(pcm, channels=2, rate=44100):
    signal = np.frombuffer(pcm, '<i2').reshape(-1, channels).mean(1)
    if rate != 44100:
        signal = np.interp(np.arange(0, len(signal), rate / 44100), np.arange(len(signal)), signal)
    x = chroma_energy_profile(signal)
    x -= x.mean(1, keepdims=True)
    return x / np.maximum(np.linalg.norm(x, axis=1, keepdims=True), 1e-12)


def correlation(x, y, delay):
    y = y[delay:]
    n = min(len(x), len(y))
    active = x[:n].any(1) & y[:n].any(1)
    return (x[:n][active] * y[:n][active]).sum(1).mean() if active.any() else np.nan


def audit(tool, root):
    exact = 0
    scores = []
    refs = {'MAIN0C': 'secure_place_ref.wav', 'MAIN05': 'front_hall_ref.wav'}
    for sap in sorted(root.glob('*.SAP')):
        pcm = decode(sap)
        if pcm != subprocess.check_output([tool, sap]):
            raise ValueError(f'Decoder disagreement on {sap.name}')
        exact += 1
        bgm = sap.with_suffix('.BGM')
        if sap.stem.startswith("SUB") and not bgm.exists():
            bgm = root / ("SUB_" + sap.stem[3:] + ".BGM")
        if not bgm.exists():
            continue
        header = sap.read_bytes()[:36]
        y = features(pcm, int.from_bytes(header[30:32], 'little'), int.from_bytes(header[32:36], 'little'))
        renders = [features(subprocess.check_output([tool, bgm, offset])) for offset in ['1', '0']]
        pair = [correlation(x, y, 2) for x in renders]
        print(sap.stem, 'SAP', *np.round(pair, 4))
        scores.append(pair)
        if sap.stem in refs:
            ref = features(decode(Path(refs[sap.stem])))
            print(sap.stem, 'WAV', *np.round([correlation(x, ref, 0) for x in renders], 4))
    a = np.asarray(scores)
    print('Exact SAP decodes', exact, 'pairs', len(a), 'median (+1, 0)', np.nanmedian(a, axis=0),
          'improved', (a[:, 1] > a[:, 0]).sum(), 'undefined', (~np.isfinite(a)).any(1).sum())


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as scratch:
        tool = Path(scratch) / 'audio'
        sources = ['BGMParser', 'RE2VABDecoder', 'RE2BGMSynthesizer', 'RE2SAPDecoder']
        subprocess.run(['swiftc', '-O', *[f'Sources/RE2PLAY/{s}.swift' for s in sources],
                        'tests/audio-audit/main.swift', '-o', tool], check=True)
        audit(tool, Path(os.environ['RE2PLAY_TEST_BGM_DIR']))
