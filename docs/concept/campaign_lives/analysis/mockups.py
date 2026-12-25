"""Draws the screen flow mockups of the campaign concept (section 7). Run: python3 mockups.py
Writes images/flow-<a|b|c>-<portrait|landscape>.png. Needs node with playwright (Chromium)."""
import json
import os
import subprocess
import tempfile

OUT = os.path.join(os.path.dirname(os.path.abspath(__file__)), '..', 'images')

CHAPTERS = [('1', 'Foundations', 'Antiquity', 30, 30), ('2', 'Alexander', 'Antiquity', 12, 30),
            ('3', 'Hannibal', 'Antiquity', 0, 30), ('4', 'Caesar', 'Antiquity', 21, 30),
            ('5', 'Genghis Khan', 'Middle Ages', 0, 30), ('6', 'Frederick', 'Gunpowder', 0, 30),
            ('7', 'Napoleon', 'Gunpowder', 0, 30), ('8', 'Great War', 'Industry', 0, 30),
            ('9', 'Normandy', 'Modern', 0, 30), ('10', 'Tomorrow', 'Digital', 0, 30)]
MISSIONS = [('1', 'The Pirates', 3), ('2', 'Bibracte', 2), ('3', 'The White Cliffs', 1), ('4', 'Gergovia', 0),
            ('5', 'Alesia', 0), ('6', 'The Rubicon', 0), ('7', 'Pharsalus', 0), ('8', 'Alexandria', 0),
            ('9', 'Thapsus', 0), ('10', 'Munda', 0)]
CARD = 'A young Roman, taken by pirates, laughs at the ransom they ask.'
BRIEF = 'Vercingetorix is inside, and all Gaul is coming to free him. Close the ring, then look outward.'

CSS = '''
*{box-sizing:border-box;margin:0;padding:0;font-family:Inter,Roboto,DejaVu Sans,sans-serif}
body{background:#2a2f38;padding:16px;display:flex;flex-wrap:wrap;gap:16px;width:var(--sheet)}
.shot{width:var(--w);}
.cap{color:#fff;font-size:13px;margin-bottom:6px}
.ph{width:var(--w);height:var(--h);background:linear-gradient(#101826,#1a2638);border-radius:18px;overflow:hidden;position:relative;color:#EFE8DA;border:2px solid #000}
.box{background:#131A24ee;border:1px solid #E3C27E59;border-radius:12px;padding:12px}
.gold{color:#E3C27E}.mut{color:#B8BFC9}.sm{font-size:12px}.md{font-size:14px}.lg{font-size:19px;font-weight:600}
.pad{padding:12px}.col{display:flex;flex-direction:column;gap:8px}.row{display:flex;gap:8px;align-items:center}
.btn{display:inline-flex;align-items:center;justify-content:center;min-height:44px;padding:0 16px;border-radius:22px;border:1px solid #E3C27E;color:#E3C27E;font-size:14px}
.btn.fill{background:#E3C27E;color:#131A24;font-weight:700}
.bar{height:5px;border-radius:3px;background:#ffffff22}.bar i{display:block;height:5px;background:#E3C27E;border-radius:3px}
.map{position:absolute;inset:0;background:
 radial-gradient(circle at 30% 40%,#6f8f4e 0 90px,transparent 91px),
 linear-gradient(160deg,#4c7a45,#5d8a4c 55%,#3f6d93 56%,#3f6d93 66%,#5d8a4c 67%)}
.u{position:absolute;width:22px;height:22px;border-radius:50%;border:2px solid #fff;background:#5B9BE6}
.u.e{background:#c0453a}.u.a{background:#4caf7d}
.dim{position:absolute;inset:0;background:#000a;display:flex;align-items:center;justify-content:center;padding:16px}
.stars{color:#E3C27E;letter-spacing:1px}
.dot{width:11px;height:11px;border-radius:50%;border:1px solid #E3C27E}.dot.on{background:#E3C27E}
'''


def stars(n):
    return '★' * n + '☆' * (3 - n)


def units():
    spots = [(20, 62, ''), (26, 58, ''), (32, 63, ''), (25, 68, ''), (38, 66, 'a'), (44, 70, 'a'),
             (55, 28, 'e'), (62, 24, 'e'), (68, 30, 'e'), (60, 34, 'e'), (74, 26, 'e'), (50, 22, 'e')]
    return ''.join(f'<span class="u {c}" style="left:{x}%;top:{y}%"></span>' for x, y, c in spots)


def header(title, back=True):
    return (f'<div class="row pad" style="padding-bottom:4px">{"<span class=btn style=min-height:36px>‹ Back</span>" if back else ""}'
            f'<span class="lg">{title}</span></div>')


def bar(won, all_):
    return f'<div class="bar"><i style="width:{100 * won / all_}%"></i></div>'


# --- chapter choice ---------------------------------------------------------------------------------------------
def choose_a(land):
    items = []
    for n, name, era, won, al in CHAPTERS[:8 if land else 7]:
        on = n == '4'
        items.append(f'<div class="box" style="{"border-color:#E3C27E;" if on else ""}min-width:{150 if land else 0}px;padding:8px 10px">'
                     f'<div class="sm mut">{n} · {era}</div><div class="md gold">{name}</div>'
                     f'<div class="sm">{won} of {al} ★</div>{bar(won, al)}</div>')
    flow = ('<div class="row pad" style="overflow:hidden;align-items:stretch">' + ''.join(items[1:6]) + '</div>') if land else \
        ('<div class="col pad" style="border-left:2px solid #E3C27E66;margin-left:14px">' + ''.join(items) + '</div>')
    extra = '<div class="pad sm mut">Swipe along time: antiquity → today</div>' if land else ''
    return header('Campaign') + flow + extra


def choose_b(land):
    n, name, era, won, al = CHAPTERS[3]
    card = (f'<div class="box col" style="flex:1;justify-content:flex-end;height:{250 if land else 520}px;background:'
            f'linear-gradient(#24324c,#131A24)"><div class="sm mut">Chapter {n} of 10 · {era}</div><div class="lg gold">{name}</div>'
            f'<div class="md mut">{CARD}</div><div class="sm">{won} of {al} stars</div>{bar(won, al)}'
            f'<span class="btn fill">Open chapter</span></div>')
    side = '<div style="width:26px;opacity:.45" class="box"></div>'
    dots = '<div class="row" style="justify-content:center">' + ''.join(f'<span class="dot {"on" if i == 3 else ""}"></span>' for i in range(10)) + '</div>'
    return header('Campaign') + f'<div class="row pad">{side}{card}{side}</div>{dots}'


def choose_c(land):
    rows = []
    for n, name, era, won, al in CHAPTERS[:(4 if land else 8)]:
        open_ = n == '4'
        rows.append(f'<div class="box" style="padding:8px 12px"><div class="row" style="justify-content:space-between">'
                    f'<span class="md gold">{n}. {name}</span><span class="sm mut">{era}</span></div>'
                    f'<div class="sm">{won} of {al} stars</div>{bar(won, al)}'
                    f'{"<div class=sm style=margin-top:6px>" + CARD + "</div>" if open_ else ""}</div>')
    return header('Campaign') + '<div class="col pad">' + ''.join(rows) + '</div>'


# --- mission list -----------------------------------------------------------------------------------------------
def list_a(land):
    cells = ''.join(f'<div class="box" style="padding:6px 10px;display:flex;justify-content:space-between;min-height:44px;align-items:center;{"border-color:#E3C27E" if n == "5" else ""}">'
                    f'<span class="md"><b class="gold">{n}</b> {m}{" ⚔" if n == "10" else ""}</span><span class="stars sm">{stars(s)}</span></div>'
                    for n, m, s in MISSIONS)
    grid = f'display:grid;grid-template-columns:{"1fr 1fr" if land else "1fr"};gap:{4 if land else 6}px'
    return header('4 · Caesar') + f'<div class="pad" style="{grid}">{cells}</div>'


def list_b(land):
    pos = [(12, 80), (30, 68), (16, 55), (38, 46), (60, 52), (78, 40), (58, 30), (36, 22), (58, 14), (80, 8)]
    if land:
        pos = [(6, 70), (15, 40), (25, 65), (34, 35), (44, 60), (54, 30), (63, 62), (72, 38), (82, 62), (91, 32)]
    nodes = ''.join(
        f'<div style="position:absolute;left:{x}%;top:{y}%;width:44px;height:44px;margin:-22px;border-radius:50%;border:2px solid #E3C27E;'
        f'background:{"#E3C27E" if n == "5" else "#131A24"};color:{"#131A24" if n == "5" else "#EFE8DA"};display:flex;align-items:center;justify-content:center;font-weight:700">'
        f'{"⚔" if n == "10" else n}</div><div class="sm stars" style="position:absolute;left:{x}%;top:calc({y}% + 24px);transform:translateX(-50%)">{stars(s)}</div>'
        for (n, m, s), (x, y) in zip(MISSIONS, pos))
    line = ' '.join(f'{x},{y}' for x, y in pos)
    return (header('Caesar') + f'<div style="position:absolute;inset:56px 8px 70px"><svg width="100%" height="100%" viewBox="0 0 100 100" preserveAspectRatio="none">'
            f'<polyline points="{line}" fill="none" stroke="#E3C27E55" stroke-width="1" stroke-dasharray="3 2" vector-effect="non-scaling-stroke"/></svg>'
            f'<div style="position:absolute;inset:0">{nodes}</div></div>'
            '<div class="box row" style="position:absolute;left:8px;right:8px;bottom:8px;justify-content:space-between;padding:8px 12px"><span class="md">5 · Alesia</span><span class="btn fill" style="min-height:40px">Briefing</span></div>')


def list_c(land):
    rows = ''.join(f'<div class="row" style="justify-content:space-between;min-height:{30 if land else 44}px;border-bottom:1px solid #ffffff18">'
                   f'<span class="md"><b class="gold">{n}</b>&nbsp; {m}</span><span class="stars sm">{stars(s)}</span></div>'
                   for n, m, s in MISSIONS)
    return header('Campaign') + f'<div class="pad"><div class="box"><div class="md gold">4. Caesar · Antiquity</div>{rows}</div></div>'


# --- briefing ---------------------------------------------------------------------------------------------------
def brief_body():
    return (f'<div class="sm mut">Chapter 4 · Mission 5 · Great battle</div><div class="lg gold">Alesia</div>'
            f'<div class="md"><i>{BRIEF}</i></div>'
            '<div class="sm gold">Three acts</div><div class="sm">1 Deploy · 2 Battle · 3 Decision</div>'
            '<div class="sm gold">Goals</div><div class="sm">• Close the inner ring</div>'
            '<div class="sm gold">Bonus stars</div><div class="sm">★ Lose no wall<br>★ Win by round 40</div>')


def brief_a(land):
    size = 'right:0;top:0;bottom:0;width:52%' if land else 'left:0;right:0;bottom:0;top:28%'
    return ('<div style="opacity:.35">' + list_a(land) + '</div>'
            f'<div class="box col" style="position:absolute;{size};border-radius:18px 18px 0 0;overflow:hidden">{brief_body()}'
            '<div class="row" style="justify-content:flex-end"><span class="btn">Back</span><span class="btn fill">Start mission</span></div></div>')


def brief_b(land):
    body = f'<div class="col pad" style="{"display:grid;grid-template-columns:1fr 1fr;gap:12px" if land else ""}"><div class="col">{brief_body()}</div>'
    pic = f'<div class="box" style="{"" if land else "margin-top:4px;"}height:{240 if land else 210}px;position:relative;overflow:hidden;padding:0"><div class="map"></div>{units()}</div>'
    return header('Alesia') + body + pic + '</div><div class="row" style="position:absolute;right:12px;bottom:12px"><span class="btn fill">Start mission</span></div>'


def brief_c(land):
    return ('<div style="opacity:.35">' + list_c(land) + '</div><div class="dim"><div class="box col" style="max-width:420px;max-height:100%;overflow:hidden">'
            f'{brief_body()}<div class="row" style="justify-content:flex-end"><span class="btn">Back</span><span class="btn fill">Start mission</span></div></div></div>')


# --- battle: acts and the army breaking ------------------------------------------------------------------------
def battle(land, inner):
    top = ('<div class="row" style="position:absolute;left:8px;right:8px;top:8px;justify-content:space-between">'
           '<span class="box sm" style="padding:6px 10px">🌾 2400 &nbsp;🪵 300</span><span class="box sm" style="padding:6px 10px">Round 14</span></div>')
    bottom = '<div class="row box" style="position:absolute;left:8px;right:8px;bottom:8px;justify-content:space-between;padding:6px"><span class="btn" style="min-height:36px">Menu</span><span class="btn fill" style="min-height:40px">End round</span></div>'
    return '<div class="map"></div>' + units() + top + inner + bottom


def battle_a(land):
    w = 'width:230px;left:8px' if land else 'left:8px;right:8px'
    inner = (f'<div class="box col" style="position:absolute;{w};top:52px;padding:8px 10px;gap:4px"><div class="row" style="justify-content:space-between"><b class="md gold">Act 2: Battle</b><span class="sm mut">Round 14 of 90</span></div>'
             '<div class="sm">◻ Hold the ring</div><div class="sm">◻ Beat the relief army</div><div class="sm mut">Enemy army: 41 of 58</div>'
             '<div class="bar"><i style="width:70%;background:#c0453a"></i></div><div class="sm mut">Breaks below 29 or if its general falls</div></div>')
    return battle(land, inner)


def battle_b(land):
    inner = ('<div class="box row" style="position:absolute;left:8px;top:52px;padding:6px 10px"><span class="dot on"></span><span class="dot on"></span><span class="dot"></span>'
             '<span class="sm gold">Act 2 of 3 · Battle</span></div>'
             '<div class="box col" style="position:absolute;left:14%;right:14%;top:34%;text-align:center;gap:4px"><div class="lg gold">The enemy army breaks!</div><div class="sm">Their general has fallen. The rest flees.</div></div>')
    return battle(land, inner)


def battle_c(land):
    inner = ('<div class="dim" style="flex-direction:column;gap:8px;text-align:center"><div class="sm mut">Alesia</div>'
             '<div class="lg gold" style="font-size:30px">Act 2 · Battle</div><div class="md">The relief army attacks from outside.<br>The town sallies from inside.</div>'
             '<span class="btn fill">Continue</span></div>')
    return battle(land, inner)


# --- the end ----------------------------------------------------------------------------------------------------
def end_body():
    return ('<div class="lg gold" style="font-size:26px">Victory</div><div class="stars" style="font-size:30px">★★☆</div>'
            '<div class="md">The enemy army broke in round 31.</div><div class="sm mut">Lose no wall ✗ · Win by round 40 ✓</div>'
            '<div class="box md" style="text-align:left"><i>Rome is his. A year later, on the Ides of March, men he had pardoned stand around him with daggers.</i></div>')


def end_a(land):
    return ('<div class="map" style="filter:brightness(.45)"></div>' + '<div class="dim" style="background:none"><div class="col" style="align-items:center;text-align:center;max-width:460px">'
            + end_body() + '<div class="row"><span class="btn">Menu</span><span class="btn">Results</span><span class="btn fill">Next mission</span></div></div></div>')


def end_b(land):
    return header('Caesar · Epilogue', False) + '<div class="col pad" style="align-items:center;text-align:center">' + end_body() + '<span class="btn fill">To the chapters</span></div>'


def end_c(land):
    return ('<div class="map" style="filter:brightness(.45)"></div><div class="dim" style="background:none"><div class="box col" style="align-items:center;text-align:center;max-width:420px">'
            + end_body() + '<div class="row"><span class="btn">Menu</span><span class="btn fill">Next chapter</span></div></div></div>')


FLOWS = {
    'a': ('Flow A: time line', [('1 Chapters', choose_a), ('2 Missions', list_a), ('3 Briefing (sheet)', brief_a),
                               ('4 Great battle: act panel', battle_a), ('5 End', end_a)]),
    'b': ('Flow B: book of lives', [('1 Chapters (swipe)', choose_b), ('2 Mission road', list_b), ('3 Briefing (full screen)', brief_b),
                                   ('4 Great battle: army breaks', battle_b), ('5 Epilogue', end_b)]),
    'c': ('Flow C: today\'s screens, grown', [('1 Chapters', choose_c), ('2 Missions (opened card)', list_c), ('3 Briefing (dialog)', brief_c),
                                            ('4 Great battle: act moment', battle_c), ('5 End', end_c)]),
}


RENDER = """
const { chromium } = require('playwright');
(async () => {
  const browser = await chromium.launch();
  for (const [html, png, width] of JSON.parse(process.argv[1])) {
    const page = await browser.newPage({ viewport: { width, height: 400 } });
    await page.goto('file://' + html);
    await page.screenshot({ path: png, fullPage: true });
    await page.close();
  }
  await browser.close();
})();
"""


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = []
    with tempfile.TemporaryDirectory() as tmp:
        for key, (title, screens) in FLOWS.items():
            for land in (False, True):
                w, h = (667, 375) if land else (375, 667)
                sheet = (w + 16) * (2 if land else 5) + 16
                shots = ''.join(f'<div class="shot"><div class="cap">{title} · {cap}</div><div class="ph">{fn(land)}</div></div>'
                                for cap, fn in screens)
                name = f'flow-{key}-{"landscape" if land else "portrait"}'
                html = os.path.join(tmp, name + '.html')
                with open(html, 'w') as f:
                    f.write(f'<meta charset="utf-8"><style>:root{{--w:{w}px;--h:{h}px;--sheet:{sheet}px}}{CSS}</style><body>{shots}</body>')
                jobs.append([html, os.path.join(OUT, name + '.png'), sheet])
        subprocess.run(['node', '-e', RENDER, json.dumps(jobs)], check=True)


if __name__ == '__main__':
    main()
