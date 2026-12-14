import json,glob,sys,collections,math
G={}
for d in sys.argv[1:]:
    for f in glob.glob(d+'/*.jsonl'):
        n=f.split('/')[-1][:-6]; arm,rest=n.split('_',1)
        try: x=json.loads(open(f).readline())
        except Exception: continue
        G[(arm,rest)]=x
keys=sorted({r for (a,r) in G if ('null',r) in G and ('A',r) in G})
def st(x):
    tr=set(x['trial']); sl=x['slots']
    ct=sum(s['cities'] for i,s in enumerate(sl) if i in tr); co=sum(s['cities'] for i,s in enumerate(sl) if i not in tr)
    return dict(share=ct/max(1,ct+co), outT=sum(1 for i,s in enumerate(sl) if i in tr and s['out'] is not None),
      outO=sum(1 for i,s in enumerate(sl) if i not in tr and s['out'] is not None), dec=bool(x['winners']),
      winT=any(w in tr for w in x['winners']) and not any(w not in tr for w in x['winners']),
      winO=any(w not in tr for w in x['winners']) and not any(w in tr for w in x['winners']))
groups=collections.defaultdict(list)
for r in keys:
    opp=r.rsplit('_',2)[0]; mode=r.rsplit('_',2)[1]
    for g in ['all','fog' if mode=='on' else 'nofog',opp,opp+'/'+mode]: groups[g].append(r)
for g in ['all','fog','nofog']+sorted(k for k in groups if k not in('all','fog','nofog')):
    rs=groups[g]
    if not rs: continue
    d=[st(G[('A',r)])['share']-st(G[('null',r)])['share'] for r in rs]
    m=sum(d)/len(d); se=(math.sqrt(sum((x-m)**2 for x in d)/(len(d)-1))/math.sqrt(len(d))) if len(d)>1 else float('nan')
    def S(arm,k): return sum(st(G[(arm,r)])[k] for r in rs)
    print(f"{g:28s} n={len(rs):2d} dShare={100*m:+5.1f}pp se={100*se:4.1f} | A: dec {S('A','dec')} soloWinT {S('A','winT')} soloWinO {S('A','winO')} outT {S('A','outT')} outO {S('A','outO')} | null: dec {S('null','dec')} soloWinT {S('null','winT')} soloWinO {S('null','winO')} outT {S('null','outT')} outO {S('null','outO')}")
