"""Paired, fixed-alignment pitch-model comparison. Run from RE2PLAY root."""
from audit import csv, features, chroma, render, Path, os, sys, tempfile, subprocess


def score(x, y):
    n = min(len(x), len(y))
    return round(float((x[:n] * y[:n]).sum(1).mean()), 5)


def compare(tool, root, folder):
    with (folder / 'sub-sequences.csv').open() as source, (folder / 'sub-pitch.csv').open('x') as output:
        writer = csv.writer(output, lineterminator='\n')
        writer.writerow(['file', 'sequence', 'sap', 'standard_spectrum', 'standard_chroma',
                         'study_spectrum', 'study_chroma'])
        for row in csv.DictReader(source):
            if not row['study_sap']:
                continue
            name, i, ref = row['file'], row['sequence'], row['study_sap']
            args = [root / (name + '.BGM'), str(int(i) - 1)]
            if name == 'SUB_00':
                args.append(root / 'MAIN01.BGM')
            y = render(tool, root / (ref + '.SAP'))
            spectrum, pitch = features(*y), chroma(*y)
            values = [name, i, ref]
            for model in ('0', '1'):
                os.environ['RE2PLAY_STUDY_PITCH'] = model
                x = render(tool, *args)
                values.extend([score(features(*x), spectrum), score(chroma(*x), pitch)])
            writer.writerow(values)
            output.flush()


if __name__ == '__main__':
    with tempfile.TemporaryDirectory() as tmp:
        exe = Path(tmp) / 'sub-pitch'
        modules = ['BGMParser', 'RE2BGMSynthesizer', 'RE2VABDecoder', 'RE2SAPDecoder']
        subprocess.run(['swiftc', '-O', *[f'Sources/RE2PLAY/{m}.swift' for m in modules],
                        'tests/sub-study/main.swift', '-o', exe], check=True)
        compare(exe, Path(os.environ['RE2PLAY_TEST_BGM_DIR']), Path(sys.argv[1]))
