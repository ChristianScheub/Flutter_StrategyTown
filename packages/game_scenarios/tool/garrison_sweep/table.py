import sys
def load(p):
    d={}
    for l in open(p):
        i,w,lv,v=l.strip().split('|'); d[(i,w,lv)]=v
    return d
import os
S=os.path.dirname(os.path.abspath(__file__))+'/'
b,a=load(S+'before.txt'),load(S+'after.txt')
ids=sorted({k[0] for k in b})
short=lambda v:v.replace(' r','/')
print('mission | model | sensible | charge | sens VE | sens Hard | silent')
for i in ids:
    cells=[]
    for w,lv in [('model','medium'),('sensible','medium'),('charge','medium'),('sensible','veryEasy'),('sensible','hardRules'),('silent','')]:
        x,y=short(b[(i,w,lv)]),short(a.get((i,w,lv),'?'))
        cells.append(x if x==y else f'{x} > {y}')
    print(i,'|',' | '.join(cells))
