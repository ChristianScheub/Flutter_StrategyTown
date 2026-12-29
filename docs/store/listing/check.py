#!/usr/bin/env python3
"""Checks the lengths of the store texts in de.md and en.md."""
import re, sys
from pathlib import Path

LIMITS = {'play.title': 30, 'play.short': 80, 'play.full': 4000, 'apple.name': 30, 'apple.subtitle': 30,
          'apple.promo': 170, 'apple.keywords': 100}
bad = 0
for lang in ('de', 'en'):
    text = Path(__file__).with_name(lang + '.md').read_text()
    blocks = dict(re.findall(r'```text (\S+)\n(.*?)\n```', text, re.S))
    for key, limit in LIMITS.items():
        value = blocks[key]
        size = len(value.encode() if key == 'apple.keywords' else value)  # Apple counts keywords in bytes
        bad += size > limit
        print(f'{lang} {key:15} {size:5} / {limit}' + ('  TOO LONG' if size > limit else ''))
sys.exit(1 if bad else 0)
