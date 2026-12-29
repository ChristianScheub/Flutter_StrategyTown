"""Draws the screen flow the owner chose (concept section 6.4): swipe through the chapters, a road of missions, the
rest as recommended by the UX expert. 360x640 portrait and 640x360 landscape, at font scale 1.3 and 2.0.
Run: python3 mockups_chosen.py -> images/chosen-<portrait|landscape>-<13|20>.png. Needs node with playwright."""
import json
import os
import subprocess
import tempfile

from mockups import CHAPTERS, MISSIONS, CARD, BRIEF, OUT, RENDER, units

CSS = '''
*{box-sizing:border-box;margin:0;padding:0;font-family:Inter,Roboto,DejaVu Sans,sans-serif}
body{background:#2a2f38;padding:16px;display:flex;flex-wrap:wrap;gap:16px;width:var(--sheet)}
.cap{color:#fff;font-size:13px;margin-bottom:6px;width:var(--w)}
.ph{width:var(--w);height:var(--h);background:linear-gradient(#101826,#1a2638);border-radius:16px;overflow:hidden;position:relative;color:#EFE8DA;border:2px solid #000;display:flex;flex-direction:column}
.gold{color:#E3C27E}.mut{color:#B8BFC9}
.sm{font-size:calc(12px*var(--fs))}.md{font-size:calc(14px*var(--fs))}.lg{font-size:calc(19px*var(--fs));font-weight:600}
.box{background:#131A24ee;border:1px solid #E3C27E59;border-radius:12px}
.head{display:flex;align-items:center;gap:8px;padding:8px 8px 4px;flex:none}
.head .btn{white-space:nowrap;flex:none}
.body{flex:1;min-height:0;overflow:hidden;position:relative;padding:4px 8px;display:flex;flex-direction:column;gap:6px}
.more:after{content:"▼ scroll";position:absolute;left:0;right:0;bottom:0;text-align:center;font-size:12px;color:#E3C27E;padding-top:18px;background:linear-gradient(transparent,#131A24 65%)}
.foot{flex:none;padding:6px 8px 8px;display:flex;gap:8px;justify-content:center;flex-wrap:wrap}
.btn{display:inline-flex;align-items:center;justify-content:center;min-height:48px;min-width:48px;padding:4px 14px;border-radius:24px;border:1px solid #E3C27E;color:#E3C27E;font-size:calc(14px*var(--fs));text-align:center}
.fill{background:#E3C27E;color:#131A24;font-weight:700}
.bar{height:6px;border-radius:3px;background:#ffffff22;flex:none}.bar i{display:block;height:6px;background:#E3C27E}
.map{position:absolute;inset:0;background:radial-gradient(circle at 30% 40%,#6f8f4e 0 70px,transparent 71px),linear-gradient(160deg,#4c7a45,#5d8a4c 55%,#3f6d93 56%,#3f6d93 66%,#5d8a4c 67%)}
.u{position:absolute;width:18px;height:18px;border-radius:50%;border:2px solid #fff;background:#5B9BE6}
.u.e{background:#c0453a}.u.a{background:#4caf7d}
.mark{position:absolute;width:40px;height:40px;margin:-11px;border:3px dashed #FFE08A;border-radius:50%}
.node{flex:none;width:48px;height:48px;border-radius:50%;border:2px solid #E3C27E;display:flex;align-items:center;justify-content:center;font-weight:700;font-size:calc(15px*var(--fs))}
.stop{display:flex;gap:8px;align-items:center;min-height:52px;flex:none}
'''


def stars(n):
    return f'<span class="gold">{"★" * n}{"☆" * (3 - n)}</span>'


def card(land):
    n, name, era, won, al = CHAPTERS[3]
    return (f'<div class="box" style="flex:1;min-width:0;min-height:0;display:flex;flex-direction:column;overflow:hidden">'
            f'<div class="body {"more" if True else ""}" style="padding:10px"><div class="sm mut">{era} · In progress ▶</div>'
            f'<div class="lg gold">{name}</div><div class="md mut">{CARD}</div><div class="sm">{won} of {al} stars</div>'
            f'<div class="bar"><i style="width:{100 * won / al}%"></i></div></div>'
            f'<div class="foot"><span class="btn fill">Open chapter</span></div></div>')


def chapters(land):
    peek = lambda n: f'<div class="box" style="width:28px;flex:none;opacity:.7;display:flex;align-items:center;justify-content:center" ><span class="md gold" style="writing-mode:vertical-rl">{n}</span></div>'
    arrow = lambda a: f'<span class="btn" style="flex:none;width:48px;padding:0">{a}</span>'
    row = f'<div style="flex:1;min-height:0;display:flex;gap:6px;align-items:stretch;margin:0 -8px">{peek("3 · Hannibal")}{card(land)}{peek("5 · Genghis")}</div>'
    nav = f'<div class="foot" style="justify-content:space-between">{arrow("‹")}<span class="btn">☰ {"All chapters · " if land else ""}4 of 10</span>{arrow("›")}</div>'
    head = f'<div class="head"><span class="btn">‹ Back</span><span class="lg">Campaign</span></div>'
    return head + f'<div class="body">{row}</div>' + nav


def overview(land):
    cells = ''.join(f'<div class="box" style="padding:6px 8px;min-height:48px;flex:none;{"border-color:#E3C27E" if n == "4" else ""}">'
                    f'<div class="md gold">{n}. {name}</div><div class="sm mut">{won} of {al} ★ · {("✓ Done" if won == al else "▶ In progress" if won else "○ Open") + (" · Last played" if n == "4" else "")}</div></div>'
                    for n, name, era, won, al in CHAPTERS)
    cols = '1fr 1fr' if land else '1fr'
    peek = '<div class="box" style="width:26px;flex:none;opacity:.55"></div>'
    nav = ('<div class="foot" style="justify-content:flex-end"><span class="btn" style="flex:none;width:48px;padding:0">›</span></div>')
    return ('<div class="head"><span class="btn">‹ Back</span><span class="lg">All chapters</span></div>'
            f'<div style="flex:1;min-height:0;display:flex;gap:6px;margin-right:-8px"><div class="body more" style="flex:1"><div style="display:grid;grid-template-columns:{cols};gap:6px">{cells}</div></div>{peek}</div>' + nav)


def stop(n, m, s, i):
    straight = False
    final = n == '10'
    label = ('⚔ ' if final else '') + m + (' · Great battle' if final else '')
    state = 'Done ✓' if s else ('Current ▶' if n == '5' else 'Open ○')
    shift = 0 if straight else (0, 28, 12)[i % 3]
    node = (f'<span class="node" style="background:{"#E3C27E" if n == "5" else "#131A24"};color:{"#131A24" if n == "5" else "#EFE8DA"}">{n}</span>')
    return (f'<div class="stop" style="margin-left:{shift}px">{node}<div style="min-width:0"><div class="md" style="line-height:1.2">{label}</div>'
            f'<div class="sm mut">{state} {stars(s) if s else ""}</div></div></div>')


def road(land):
    start = 3
    nodes = ''.join(stop(n, m, s, i) for i, (n, m, s) in enumerate(MISSIONS[start:], start))
    head = '<div class="head"><span class="btn">‹ Back</span><span class="lg">Caesar</span></div>'
    column = f'<div class="body more road" style="flex:1">{nodes}</div>'
    if land:
        detail = (f'<div class="box" style="width:44%;margin:0 8px 8px 0;display:flex;flex-direction:column;min-height:0">'
                  f'<div class="body more" style="padding:10px"><div class="lg gold">Alesia</div><div class="sm mut">Great battle · ▶ Current</div>'
                  f'<div class="md">{BRIEF}</div></div><div class="foot"><span class="btn fill">Briefing</span></div></div>')
        return head + f'<div style="flex:1;min-height:0;display:flex;gap:8px">{column}{detail}</div>'
    return head + column + '<div class="foot" style="justify-content:space-between;align-items:center"><span class="md">5 · Alesia</span><span class="btn fill">Briefing</span></div>'


def briefing(land):
    how = ('<div class="md gold">How to win</div><div class="sm">• Act 1: close the inner ring<br>• Act 2: hold the ring, beat the relief army<br>'
           '• Act 3: take Alesia<br>• The enemy flees when its general falls or fewer than 29 are left<br>• Within 90 rounds</div>')
    stars_ = '<div class="md gold">Bonus stars</div><div class="sm">★ Lose no wall · ★ Win by round 40</div>'
    pic = f'<div class="box" style="height:{150 if not land else 120}px;position:relative;overflow:hidden;flex:none"><div class="map"></div>{units()}</div>'
    story = f'<div class="md"><i>{BRIEF}</i></div>'
    head = '<div class="head"><span class="btn">‹ Back</span><span class="lg">Alesia</span></div>'
    inner = f'<div class="sm mut">Great battle · three acts</div>{how}{pic}{stars_}{story}'
    return head + f'<div class="body more">{inner}</div><div class="foot"><span class="btn fill">Start mission</span></div>'


def game(inner, land):
    top = '<div style="display:flex;justify-content:space-between;padding:6px"><span class="box sm" style="padding:4px 8px">🌾 2400</span><span class="box sm" style="padding:4px 8px">Round 14</span></div>'
    bottom = '<div class="box" style="margin:6px;padding:4px;display:flex;justify-content:space-between;align-items:center;flex:none"><span class="btn">Menu</span><span class="btn fill">End round</span></div>'
    marked = '<span class="mark" style="left:62%;top:40%"></span><span class="sm box" style="position:absolute;left:52%;top:47%;padding:0 4px">♛ General</span>'
    return (f'<div style="position:absolute;inset:0"><div class="map"></div>{units()}{marked}</div>'
            f'<div style="position:relative;display:flex;flex-direction:column;height:100%">{top}<div style="flex:1;min-height:0;position:relative">{inner}</div>{bottom}</div>')


def panel_closed(land):
    return game(f'<div class="box md" style="position:absolute;left:6px;{"width:55%" if land else "right:6px"};top:0;padding:6px 10px;min-height:48px;display:flex;align-items:center;gap:6px">'
                '<span><b class="gold">Act 2</b> · Hold the ring · Enemy 41/58 ▾</span></div>', land)


def panel_open(land):
    return game(f'<div class="box" style="position:absolute;left:6px;{"width:60%" if land else "right:6px"};top:0;max-height:{"162px" if land else "160px"};overflow:hidden">'
                '<div class="body more" style="padding:8px 10px;max-height:150px"><div class="md gold"><b>Act 2: Battle</b> ▴</div><div class="sm">◻ Hold the ring ⌖</div><div class="sm">◻ Beat the relief army ⌖</div>'
                '<div class="sm mut">Enemy army: 41 of 58 units</div><div class="sm mut">Flees below 29 units or if its general falls</div><div class="sm mut">Round 14 of 90</div></div></div>', land)


def act(land):
    return ('<div class="map" style="filter:brightness(.3)"></div><div class="body more" style="justify-content:center;text-align:center;z-index:1">'
            '<div class="sm mut">Alesia</div><div class="lg gold">Act 2 · Battle</div><div class="md">The relief army has arrived, and the town sallies.</div>'
            '<div class="md"><b>New goal:</b> Hold the ring</div></div><div class="foot" style="position:relative"><span class="btn fill">Continue</span></div>')


def flees(land):
    return game('<div class="box" style="position:absolute;left:8%;right:8%;top:20%;text-align:center;padding:8px"><div class="md gold"><b>The enemy army flees!</b></div>'
                '<div class="sm">The enemy general has fallen. The rest flees.</div></div>', land)


def ending(last, land):
    text = 'Rome is his. A year later, on the Ides of March, men he had pardoned stand around him with daggers.'
    body = ('<div class="lg gold">Victory ✓</div><div class="lg">' + stars(2) + '</div><div class="md">The enemy army fled in round 31.</div>'
            '<div class="sm mut">✗ Lose no wall · ✓ Win by round 40</div>' + (f'<div class="box md" style="padding:8px"><i>{text}</i></div>' if last else ''))
    buttons = ('<span class="btn">Menu</span><span class="btn fill">Next chapter</span>' if last else
               '<span class="btn">Menu</span><span class="btn">Results</span><span class="btn fill">Next mission</span>')
    return ('<div class="map" style="filter:brightness(.3)"></div><div class="body more" style="z-index:1;text-align:center">' + body +
            f'</div><div class="foot" style="position:relative">{buttons}</div>')


SCREENS = [('1 Page 1: all chapters (list)', overview), ('2 A chapter card (start page)', chapters), ('3 Mission road', road), ('4 Briefing', briefing),
           ('5 Battle: panel closed', panel_closed), ('5b Panel open', panel_open), ('6 New act', act), ('7 Army flees', flees),
           ('8 End', lambda land: ending(False, land)), ('8b End, mission 10', lambda land: ending(True, land))]


# Only what really overflows shows the scroll mark.
ROAD = "<script>document.querySelectorAll('.road').forEach(r => { const b = r.getBoundingClientRect(); const pts = [...r.querySelectorAll('.node')].map(n => { const c = n.getBoundingClientRect(); return (c.left - b.left + c.width / 2) + ',' + (c.top - b.top + c.height / 2); }).join(' '); const svg = document.createElementNS('http://www.w3.org/2000/svg', 'svg'); svg.setAttribute('style', 'position:absolute;left:0;top:0;width:100%;height:100%;z-index:0'); svg.innerHTML = '<polyline points=\"' + pts + '\" fill=\"none\" stroke=\"#E3C27E\" stroke-width=\"2\" stroke-dasharray=\"5 4\"/>'; r.prepend(svg); r.querySelectorAll('.stop').forEach(s => s.style.position = 'relative'); })</script>"
SCROLL = "<script>document.querySelectorAll('.more').forEach(e => { if (e.scrollHeight <= e.clientHeight + 2) e.classList.remove('more'); })</script>"


def main():
    os.makedirs(OUT, exist_ok=True)
    jobs = []
    with tempfile.TemporaryDirectory() as tmp:
        for scale, fs in (('13', 1.3), ('20', 2.0)):
            for land in (False, True):
                w, h = (640, 360) if land else (360, 640)
                per_row = 2 if land else 5
                sheet = (w + 16) * per_row + 16
                shots = ''.join(f'<div><div class="cap">{cap} · font {fs}</div><div class="ph">{fn(land)}</div></div>' for cap, fn in SCREENS)
                name = f'chosen-{"landscape" if land else "portrait"}-{scale}'
                html = os.path.join(tmp, name + '.html')
                with open(html, 'w') as f:
                    f.write(f'<meta charset="utf-8"><style>:root{{--w:{w}px;--h:{h}px;--sheet:{sheet}px;--fs:{fs}}}{CSS}</style><body>{shots}{ROAD}{SCROLL}</body>')
                jobs.append([html, os.path.join(OUT, name + '.png'), sheet])
        subprocess.run(['node', '-e', RENDER, json.dumps(jobs)], check=True)


if __name__ == '__main__':
    main()
