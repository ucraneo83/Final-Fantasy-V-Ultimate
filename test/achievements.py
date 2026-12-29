#!/usr/bin/env python3
"""Every achievement's rule, run in the rom's own code without an emulator: just
short of its condition it must stay locked, at the condition it must unlock
and no other with it, and the master only with all the others. The conditions
are written here from the achievements' texts, not read from
src/ex/achieve.asm. Battles are ended as the game ends them (BestKill_ext,
then BestEnd_ext).

Usage: python3 test/achievements.py [rom.sfc rom.dbg]
"""
import os
import sys

sys.path.insert(0, os.path.dirname(os.path.abspath(__file__)))
from w65 import W65, symbols

a = sys.argv[1:] or ["rom/ff5-ult.sfc", "rom/ff5-ult.dbg"]
rom, SY = open(a[0], "rb").read(), symbols(a[1])
E=SY['AchEval_ext']; K=SY['BestKill_ext']; L=0x2000
cnt=[rom[SY['UltJobAbilityCount']-0xc00000+j] for j in range(26)]
JB=SY.get('ULT_JOBDATA')
class G:
    def __init__(s):
        s.c=W65(rom); s.c.sram[L:L+2]=b'\x55\x35'; r=s.c.ram
        for i,ch in enumerate((0,1,2,3)): r[0x500+0x50*i]=ch; r[0x502+0x50*i]=1
        r[0xad6]=10
    def flag(s,n):
        b,k=(0xa14,n) if n<256 else (0xa34,n-256) if n<512 else (0xa0c,n-512); s.c.ram[b+k//8]|=1<<k%8
    def job(s,j): s.c.ram[0x840+j//8]|=0x80>>j%8
    def lvl(s,c,l):
        for i in range(4):
            if s.c.ram[0x500+0x50*i]&7==c: s.c.ram[0x502+0x50*i]=l
    def gil(s,n): s.c.ram[0x947:0x94a]=n.to_bytes(3,'little')
    def kills(s,e,n): a=L+0x40+2*(e-1); s.c.sram[a:a+2]=n.to_bytes(2,'little')
    def slots(s,ids):
        for i in range(8): s.c.ram[0x4020+2*i:0x4022+2*i]=(ids[i] if i<len(ids) else 0xffff).to_bytes(2,'little')
    def die(s,i): s.c.ram[0x221a+0x80*i]=0x80; s.c.call(K,a=s.c.ram[0x4020+2*i]|s.c.ram[0x4021+2*i]<<8,x=2*i,M=True,X=True,far=True)
    def end(s,f=0,over=0x80): s.c.ram[0x4f0:0x4f2]=f.to_bytes(2,'little'); s.c.ram[0x7bde]=over; s.c.call(SY['BestEnd_ext'],M=False,X=True,far=True)
    def kill(s,m,over=0x80): s.slots([m]); s.die(0); s.end(0,over)
    def master(s,j,who=4,d=0):
        for i in range(who):
            a=0x843+2*j+0x2c*i if j<22 else (JB&0xffff)+8*i+2*(j-22); s.c.ram[a+1]=(cnt[j]-d)<<4
    def ev(s):
        s.c.call(E,far=True); return {i for i in range(95) if s.c.sram[L+0x10+i//8]>>i%8&1}
J=dict(zip('knight monk thief dragoon ninja samurai berserker ranger mystic white black time summoner blue red beast chemist geomancer bard dancer mime free necro oracle cannon gladiator'.split(),range(26)))
T={}
def t(n,yes,no=lambda g:None): T[n]=(yes,no)
for n,f in {1:21,3:32,5:36,12:45,16:43,17:74,20:85,25:69,28:93,29:100,32:331,33:121,34:336,43:376,47:391,92:522}.items(): t(n,lambda g,f=f:g.flag(f))
for n,j in {2:'knight',10:'time',15:'ninja',18:'samurai',41:'mime'}.items(): t(n,lambda g,j=j:g.job(J[j]))
for n,c,l in [(6,0,10),(7,1,10),(8,2,10),(9,3,10),(21,0,25),(22,1,25),(24,2,25),(23,3,25),(50,0,50),(53,1,50),(52,2,50),(51,3,50),(79,0,75),(80,1,75),(81,2,75),(82,3,75),(85,0,99),(86,1,99),(87,2,99),(88,3,99)]: t(n,lambda g,c=c,l=l:g.lvl(c,l),lambda g,c=c,l=l:g.lvl(c,l-1))
for n,v in {13:10000,19:50000,35:200000,44:500000}.items(): t(n,lambda g,v=v:g.gil(v),lambda g,v=v:g.gil(v-1))
for n,v in {4:100,14:300,27:1000,38:2000}.items(): t(n,lambda g,v=v:g.kills(1,v),lambda g,v=v:g.kills(1,v-1))
def ents(g,k): [g.kills(e,1) for e in range(1,k+1)]
for n,v in {11:32,26:96,37:192,93:323}.items(): t(n,lambda g,v=v:ents(g,v),lambda g,v=v:ents(g,v-1))
for n,j in {48:'monk',49:'thief',54:'ninja',55:'blue',56:'knight',57:'white',58:'ranger',59:'black',60:'summoner',61:'geomancer',62:'berserker',63:'mystic',64:'bard',65:'time',66:'red',67:'samurai',68:'beast',69:'dragoon',70:'dancer',71:'chemist',74:'mime',75:'oracle',76:'gladiator',77:'cannon',90:'necro'}.items(): t(n,lambda g,j=J[j]:g.master(j),lambda g,j=J[j]:(g.master(j,4,1),g.master(j,3)))
ja=[j for j in range(26) if j!=21]
t(91,lambda g:[g.master(j) for j in ja],lambda g:([g.master(j) for j in ja],g.master(15,4,1)))
def krile(g): g.c.ram[0x500+0xa0]=4
t(30,lambda g:g.flag(15),lambda g:(g.flag(15),g.flag(193))); t(31,krile)
t(36,lambda g:[g.flag(f) for f in(131,142,145,147)],lambda g:[g.flag(f) for f in(131,142,145)])
def mp(g,m): g.c.ram[0xad6:0xad8]=m.to_bytes(2,'little')
t(39,lambda g:mp(g,317),lambda g:mp(g,316))
W=[21,11,12,31,39,47,69,78,61,55,74,81]
def wp(g,k): g.c.ram[0x640:0x640+k]=bytes(W[:k])
t(40,lambda g:wp(g,12),lambda g:wp(g,11))
t(42,lambda g:[g.flag(f) for f in(370,371,372,373,375,377)],lambda g:[g.flag(f) for f in(370,371,372,373,375)])
def neo(g,dead=False,parts=(3,4,5,6),over=0x80):
    g.slots((0x14e,0x14f,0x113,0x16b,0x16c,0x16d,0x16e))
    if dead: g.c.ram[0x201a+0x80]=0x80
    for i in parts: g.die(i)
    g.end(495,over)
t(45,neo,lambda g:neo(g,over=0x40)); t(46,neo,lambda g:neo(g,True))
t(72,lambda g:g.kill(0x169),lambda g:g.kill(0x169,0x40)); t(73,lambda g:g.kill(0xfd),lambda g:g.kill(0xfd,0x40))
def forms(g,f,ids,i): g.slots(ids); g.die(i); g.end(f)
# Enuo counts by slot 3, whichever of his parts dies; Omega Mk.II in any of its three forms
t(83,lambda g:forms(g,599,(0x18d,0x18e,0x18e,0x18c,0x18f),0))
t(84,lambda g:forms(g,595,(0x182,0x183,0x184),2)); t(89,lambda g:g.kill(0x185))
def walk(g): g.flag(0x19f); mp(g,509); g.ev(); mp(g,1)
t(78,walk,lambda g:(mp(g,509),g.ev(),mp(g,1)))
def ch(g,k):
    for i in range(k): g.c.ram[0x9d4+i//8]|=1<<i%8
t(94,lambda g:ch(g,270),lambda g:ch(g,269))


# those that rightly come together: Neo Exdeath beaten with no one dead, the
# last job mastered completes them all, the last bestiary entry is Enuo
WITH = {45: {46}, 91: {68}, 93: {83}}


def main():
    bad = 0
    for i in range(3):
        g = G()
        forms(g, 595, (0x182, 0x183, 0x184), i)
        if 84 not in g.ev():
            bad += 1
            print("Omega Mk.II's form", i, "does not count")
    for n in range(1, 95):
        yes, no = T[n]
        at, short = G(), G()
        yes(at)
        no(short)
        at, short = at.ev(), short.ev()
        if n in short or n not in at:
            bad += 1
            print(f"achievement {n}: at its condition {n in at}, just short {n in short}")
        if at - short - {n} - WITH.get(n, set()):
            bad += 1
            print(f"achievement {n}: others unlocked with it: {sorted(at - short - {n})}")
    # every bestiary entry can be filled: each has a monster that counts for it
    for left, want in ((0x7F, True), (0x3F, False)):
        g = G()
        g.c.sram[L + 0x10:L + 0x1C] = bytes([0xFE] + [0xFF] * 10 + [left])
        if (0 in g.ev()) != want:
            bad += 1
            print("the master:", not want, "with", "all" if want else "all but one")
    g, seen = G(), set()
    for m in range(512):
        g.kill(m)
    neo(g)
    for e in range(323):
        if not (g.c.sram[L + 0x40 + 2 * e] | g.c.sram[L + 0x41 + 2 * e] << 8):
            bad += 1
            print("bestiary entry", e + 1, "no monster fills it")
    print(f"{len(T)} achievements, the master and the bestiary: {bad} wrong")
    return bool(bad)


if __name__ == "__main__":
    sys.exit(main())
