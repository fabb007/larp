import pickle,bisect,collections,sys,re
procs=pickle.load(open('/home/user/sym/procs.pkl','rb')); starts=[p[0] for p in procs]
BASE=0x7ff7e18e0000
def sym(a):
    if not (BASE<=a<BASE+0x3400000): return None
    r=a-BASE; i=bisect.bisect_right(starts,r)-1
    if i>=0 and r<procs[i][0]+procs[i][1]: return procs[i][2]
    return '?larp+%x'%r
def short(n):
    n=re.sub(r'<.*>','',n) if n.count('<')<6 else n[:120]
    return n[:110]
def reg(a):
    if BASE<=a<BASE+0x3400000: return 'larp'
    if 0x7ffd87f70000<=a<0x7ffd90000000: return 'game'
    if 0x7ffd77000000<=a<0x7ffd78400000: return 'driver'
    if 0x7ffdaa000000<=a<0x7ffdac000000: return 'd3d12'
    if a>=0xffff000000000000: return 'kernel'
    return 'other'
src=sys.argv[1]
n=0; selfc=collections.Counter(); incl=collections.Counter(); drvcaller=collections.Counter(); hit=0; larpleaf=0
for line in open(src):
    p=line.split(); fr=[int(x,16) for x in p[3:]]; n+=1
    r0=reg(fr[0])
    if r0=='larp':
        larpleaf+=1; s=sym(fr[0]); selfc[short(s)]+=1
        if not s.startswith('?'): hit+=1
    elif r0 in ('driver','d3d12','kernel','other'):
        c=next((sym(a) for a in fr if reg(a)=='larp'),None)
        if c: drvcaller[short(c)]+=1
    seen=set()
    for a in fr:
        if reg(a)=='game': break   # stop at game code: inclusive within the larp call
        s=sym(a)
        if s:
            k=short(s)
            if k not in seen: seen.add(k); incl[k]+=1
print('samples',n,'larp leaf',larpleaf,'resolved',hit)
print('\n== self time (larp leaf)')
for k,v in selfc.most_common(25): print('%5.1f%%  %s'%(100*v/n,k))
print('\n== larp function that called into driver/d3d12/kernel')
for k,v in drvcaller.most_common(15): print('%5.1f%%  %s'%(100*v/n,k))
print('\n== inclusive (larp frames above game code)')
for k,v in incl.most_common(40): print('%5.1f%%  %s'%(100*v/n,k))
