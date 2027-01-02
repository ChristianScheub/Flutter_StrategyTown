import json,os
os.chdir('/tmp/claude-0/s/549662448422/scratchpad/airreach2')
d=lambda a,b:abs(a[0]-b[0])+abs(a[1]-b[1])
def sc(rs,bases,i0=0):
    ar=ok=sh=0
    for i,r in enumerate(rs):
        if not r['e'] or not r['f']: continue
        for f in r['f']:
            n=max(sum(d(q,t)<=f[2] for t in r['e']) for q in bases(i,f)); ar+=1; ok+=n>=1; sh+=n/len(r['e'])
    return f"{100*ok/ar:4.0f}% ({100*sh/ar:3.0f}%)"
def reach_round(rs,p): return next((i for i,r in enumerate(rs) if sum(d(u,p)<=3 for u in r['m'])>=2),None)
import sys
for id,fwd,strip in json.load(open('plan.json')):
    rs=json.load(open(id+'.json'))['rounds']; k=reach_round(rs,strip) if strip else None
    today=sc(rs,lambda i,f:[f[:2]]); a=sc(rs,lambda i,f:[f[:2],fwd]) if fwd else '-'
    b=sc(rs,lambda i,f:[f[:2]]+([strip] if k is not None and i>k else [])) if strip else '-'
    c=sc(rs,lambda i,f:[f[:2],fwd or f[:2]]+([strip] if k is not None and i>k else [])) if strip else '-'
    print(f"{id:10} today {today:13} forward {str(fwd):9} {a:13} strip {str(strip):9} from round {k}: {b:13} both {c}   own troops at start x {min(u[0] for u in rs[0]['m'])}..{max(u[0] for u in rs[0]['m'])} base {rs[0]['b']}")
