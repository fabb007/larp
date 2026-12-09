import pickle,bisect,collections,sys,statistics as st
T,F,Z,C,P=pickle.load(open('data.pkl','rb'))
Cs={t:[c[0] for c in v] for t,v in C.items()}
Ps={c:[x[0] for x in v] for c,v in P.items()}
def on_cpu(cpu,t):
    v=P.get(cpu); 
    if not v: return 0
    i=bisect.bisect_right(Ps[cpu],t)-1
    while i>=0 and i>len(v)-5 or i>=0:
        s,e,tid=v[i]
        if s<=t and (e<0 or t<=e+2000): return tid
        return v[i][2] if i>=0 else 0
    return 0
# innermost zone at time
Zs={t:v for t,v in Z.items()}
def zone_at(t,tm):
    best=None
    for s,e,d,n in Zs.get(t,[]):
        if s>tm: break
        if s<=tm<(e if e>0 else 1<<62):
            if best is None or d>=best[0]: best=(d,n)
    return best[1] if best else '-'
def walk(tid,t,stop,acc,path,depth=0):
    while t>stop and depth<400:
        depth+=1
        v=C.get(tid); 
        if not v: acc[('?',tid,'no cs')]+=t-stop; return
        i=bisect.bisect_right(Cs[tid],t)-1
        if i<0: acc[('?',tid,'no cs')]+=t-stop; return
        s,e,wk,cpu,wcpu,rs,stt=v[i]
        if e>0 and t>e:  # thread was off-cpu at t: blocked from e to t ... should not happen in backward walk except start
            acc[(T.get(tid,str(tid)),'blocked(start)')]+=t-max(e,stop); t=e; continue
        a=max(s,stop)
        acc[(T.get(tid,str(tid)),'run',zone_at(tid,(a+t)//2))]+=t-a
        path.append((tid,a,t,'run'))
        t=s
        if t<=stop: return
        if wk<s:
            a=max(wk,stop); acc[(T.get(tid,str(tid)),'ready-wait (CPU busy)')]+=t-a; t=wk
            if t<=stop: return
            waker=on_cpu(wcpu,wk)
        else:
            # no wakeup recorded: previous switch-out reason
            pe=v[i-1][1] if i>0 else stop
            a=max(pe,stop); acc[(T.get(tid,str(tid)),'off-cpu (no wake info)',zone_at(tid,(a+t)//2))]+=t-a; t=pe; continue
        pe=v[i-1][1] if i>0 else stop
        if waker and waker!=tid and waker in T and t-pe>20000:
            path.append((tid,pe,t,'woken by %s'%T.get(waker,waker)))
            tid=waker; continue
        a=max(pe,stop)
        acc[(T.get(tid,str(tid)),'blocked, woken by '+('idle/kernel' if not waker or waker not in T else 'self'),zone_at(tid,(a+t)//2))]+=t-a
        t=pe
rec=[t for t,n in T.items() if n=='title: records lists']
ph=sorted((s,e,t,n) for t in rec for s,e,d,n in Z.get(t,[]) if d==0 and n.startswith('title records phase'))
b62=[(s,t) for s,e,t,n in ph if 'phase 62' in n]
acc=collections.Counter(); tot=0
lo,hi=int(sys.argv[1]),int(sys.argv[2])
for i in range(lo,hi):
    s0,t0=b62[i]; s1,t1=b62[i+1]; path=[]
    walk(t1,s1,s0,acc,path); tot+=s1-s0
print('frames',hi-lo,'avg %.1f ms'%(tot/1e6/(hi-lo)))
for k,v in acc.most_common(40): print('%6.2f ms/frame %5.1f%%  %s'%(v/1e6/(hi-lo),100*v/tot,' | '.join(map(str,k))))
if len(sys.argv)>3:
    i=int(sys.argv[3]); s0,t0=b62[i]; s1,t1=b62[i+1]; path=[]
    walk(t1,s1,s0,collections.Counter(),path)
    path.reverse(); merged=[]
    for tid,a,b,k in path:
        lab=(T.get(tid,'') or str(tid))+' '+(zone_at(tid,(a+b)//2) if k=='run' else k)
        if merged and merged[-1][0]==lab: merged[-1][2]=b
        else: merged.append([lab,a,b])
    for lab,a,b in merged:
        if b-a>300000: print('%6.1f..%6.1f (%5.1f) %s'%((a-s0)/1e6,(b-s0)/1e6,(b-a)/1e6,lab))
