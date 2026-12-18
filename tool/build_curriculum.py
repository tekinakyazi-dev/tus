"""TUS ana başlık / alt başlık listesini Excel'den lib/tus_curriculum.dart dosyasına yazar.

Kullanım: python3 tool/build_curriculum.py TUS_Ders_Konu_ve_Alt_Basliklar.xlsx
Excel'in ilk sayfası: Test Alanı | Branş | Ana Başlık | Alt Başlık | ...
"""
import json
import sys
from collections import OrderedDict

import openpyxl

# Excel'deki branş adı -> uygulamadaki ders kimliği
BRANCH_TO_ID = {
    'Anatomi': 'anatomi',
    'Fizyoloji': 'fizyoloji',
    'Histoloji ve Embriyoloji': 'histoloji',
    'Tıbbi Biyokimya': 'biyokimya',
    'Tıbbi Mikrobiyoloji': 'mikrobiyoloji',
    'Tıbbi Patoloji': 'patoloji',
    'Tıbbi Farmakoloji': 'farmakoloji',
    'Dahiliye': 'dahiliye',
    'Pediatri': 'pediatri',
    'Genel Cerrahi': 'cerrahi',
    'Kadın Doğum': 'kadindogum',
    'Küçük Stajlar': 'kucukstajlar',
}


def clean(v):
    return ' '.join(str(v).split()) if v is not None else ''


def main(path, out='lib/tus_curriculum.dart'):
    ws = openpyxl.load_workbook(path, read_only=True, data_only=True).worksheets[0]
    rows = list(ws.iter_rows(values_only=True))
    head = [clean(c) for c in rows[0]]
    bi, ai, si = head.index('Branş'), head.index('Ana Başlık'), head.index('Alt Başlık')
    data = OrderedDict()
    for r in rows[1:]:
        b, a, s = clean(r[bi]), clean(r[ai]), clean(r[si])
        if not (b and a and s):
            continue
        sid = BRANCH_TO_ID[b]
        subs = data.setdefault(sid, OrderedDict()).setdefault(a, [])
        if s not in subs:
            subs.append(s)
    lines = [
        '// Bu dosya tool/build_curriculum.py ile Excel listesinden üretildi; elle değiştirme.',
        '// Ders kimliği -> ana başlıklar -> alt başlıklar (her alt başlık uygulamada bir konudur).',
        '',
        'const tusCurriculum = <String, List<(String, List<String>)>>{',
    ]
    for sid, groups in data.items():
        lines.append(f"  '{sid}': [")
        for a, subs in groups.items():
            lines.append(f'    ({json.dumps(a, ensure_ascii=False)}, [')
            for s in subs:
                lines.append(f'      {json.dumps(s, ensure_ascii=False)},')
            lines.append('    ]),')
        lines.append('  ],')
    lines.append('};')
    text = '\n'.join(lines) + '\n'
    text = text.replace('$', r'\$')
    with open(out, 'w', encoding='utf-8') as f:
        f.write(text)
    n = sum(len(s) for g in data.values() for s in g.values())
    print(f'{len(data)} ders, {sum(len(g) for g in data.values())} ana başlık, {n} alt başlık -> {out}')


if __name__ == '__main__':
    main(*sys.argv[1:])
