import sys,collections
exec(open('/home/user/symb.py').read().split("src=sys.argv[1]")[0])
c=collections.Counter(); n=0
for line in open(sys.argv[1]):
    p=line.split(); fr=[int(x,16) for x in p[3:]]; n+=1
    if reg(fr[0]) in ('driver','d3d12','kernel','other'):
        a=next((a for a in fr if reg(a)=='larp'),None)
        if a: c[a-BASE]+=1
for a,v in c.most_common(25): print('%x %5.1f%% %s'%(a,100*v/n,short(sym(a+BASE))))
