#!/usr/bin/env python3
# Compares two PNG pictures (pure Python, no packages): mean absolute difference per channel (of 255) and the
# share of pixels that differ clearly (sum of channels over 60). Every 4th pixel is sampled.
#   python3 pngdiff.py a.png b.png
# The measure.js pictures are jpeg: convert first (macOS: sips -s format png a.jpg --out a.png). Two runs of the
# same build differ by about 0.03 of 255 (jpeg and water noise); anything over 1 is a real change in the picture.
import sys, zlib, struct
def load(p):
    d=open(p,'rb').read(); assert d[:8]==b'\x89PNG\r\n\x1a\n'
    pos=8; idat=b''; 
    while pos<len(d):
        n,=struct.unpack('>I',d[pos:pos+4]); t=d[pos+4:pos+8]; c=d[pos+8:pos+8+n]; pos+=12+n
        if t==b'IHDR': w,h,bd,ct=struct.unpack('>IIBB',c[:10])
        elif t==b'IDAT': idat+=c
    raw=zlib.decompress(idat); bpp={2:3,6:4}[ct]; stride=w*bpp
    rows=[]; prev=bytearray(stride); i=0
    for y in range(h):
        f=raw[i]; line=bytearray(raw[i+1:i+1+stride]); i+=1+stride
        for x in range(stride):
            a=line[x-bpp] if x>=bpp else 0; b=prev[x]; c=prev[x-bpp] if x>=bpp else 0
            if f==1: line[x]=(line[x]+a)&255
            elif f==2: line[x]=(line[x]+b)&255
            elif f==3: line[x]=(line[x]+((a+b)>>1))&255
            elif f==4:
                p=a+b-c; pa=abs(p-a); pb=abs(p-b); pc=abs(p-c)
                pr=a if pa<=pb and pa<=pc else (b if pb<=pc else c)
                line[x]=(line[x]+pr)&255
        rows.append(line); prev=line
    return w,h,bpp,rows
a=load(sys.argv[1]); b=load(sys.argv[2])
w,h,bpp,ra=a; _,_,_,rb=b
step=4  # sample every 4th pixel for speed
tot=0; n=0; big=0
for y in range(0,h,step):
    la=ra[y]; lb=rb[y]
    for x in range(0,w*bpp,bpp*step):
        d=abs(la[x]-lb[x])+abs(la[x+1]-lb[x+1])+abs(la[x+2]-lb[x+2])
        tot+=d; n+=1
        if d>60: big+=1
print(f"{sys.argv[1]} vs {sys.argv[2]}: mean abs diff {tot/n/3:.2f} / 255 per channel, {100*big/n:.2f} % of pixels differ by more than 60 (sum of channels)")
