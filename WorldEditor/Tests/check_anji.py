"""Check the authored dialogue against the same resources used by HSKCatalog."""
from pathlib import Path
import json
import re

root = Path(__file__).resolve().parents[2]
resources = root / 'LearnChinese/Resources'
words = json.loads((resources / 'hsk-vocabulary.json').read_text())
grammar = json.loads((resources / 'hsk-grammar.json').read_text())
levels = {w['hanzi']: w['level'] for w in words}
targets = """种植 收获 成熟 环境 气候 植物 土壤 自然 适合 丰富
价格 数量 收入 成本 利润 顾客 交易 提供 合适 质量
房东 房租 合同 押金 家具 装修 宽敞 附近 条件 维修
熟悉 信任 关心 相处 理解 失望 羡慕 习惯 印象 经历
选择 决定 计划 发展 机会 改变 坚持 积累 目标 独立""".split()
texts = []
for name in ('mei', 'bo', 'yu', 'zhou', 'li'):
    source = (root / f'WorldEditor/Anji/{name}.txt').read_text().strip()
    blocks = re.split(r'\n\s*\n', source)
    assert [len(b.splitlines()) for b in blocks] == [10] + [6]*(20 if name == 'zhou' else 18), name
    for i, row in enumerate(source.splitlines(), 1):
        if not row.strip():
            continue
        zh, py, en = row.split('|')
        assert zh and py and en and re.search(r'[\u4e00-\u9fff]', zh), (name, i)
        assert not re.search(r'[\u4e00-\u9fff]', py + en), (name, i)
        texts.append(zh)
    for b in blocks[1:]:
        lines = b.splitlines()
        assert lines[2] != lines[4] and lines[3] != lines[5]
assert len(texts) == 602
corpus = '\n'.join(texts)
for level in [1,2,3,4,5,6,None]:
    print('HSK', level or 'not listed', [t for t in targets if levels.get(t) == level and t in corpus])
print('Not used:', [t for t in targets if t not in corpus])
for token in ('随着', '虽然', '不仅', '只要', '即使', '由于', '原来', '越来越'):
    print(token, corpus.count(token), 'uses;', [(g['pattern'], g['level']) for g in grammar if token in g['pattern']])
