import pickle,bisect,collections,statistics as st
T,F,Z,C,P=pickle.load(open('data.pkl','rb'))
Cs={t:[c[0] for c in v] for t,v in C.items()}
def runstats(tid,a,b):
    v=C.get(tid,[]); i=max(bisect.bisect_right(Cs[tid],a)-1,0); run=0; cpus=collections.Counter(); offready=0; offwait=0
    prev_end=None
    while i<len(v) and v[i][0]<b:
        s,e,wk,cpu,wcpu,rs,stt=v[i]
        if e<0: e=b
        ov=min(e,b)-max(s,a)
        if ov>0: run+=ov; cpus[cpu]+=ov
        # off gap before s
        if prev_end is not None:
            g=min(s,b)-max(prev_end[0],a)
            if g>0:
                if prev_end[1]==1 or prev_end[2] in (30,31,32,33,38): offready+=g
                else: offwait+=g
        prev_end=(e,stt,rs); i+=1
    return run,offready,offwait,cpus
rec=[t for t,n in T.items() if n=='title: records lists']
for name in ['phase 1: lighting','phase 64','phase 62','phase 67','phase 11: scene, water']:
    R=[];O=[];W=[];D=[];cp=collections.Counter()
    for t in rec:
        for s,e,d,n in Z.get(t,[]):
            if d==0 and name in n and e>0:
                r,o,w,c=runstats(t,s,e); R.append(r/1e6);O.append(o/1e6);W.append(w/1e6);D.append((e-s)/1e6); cp.update(c)
    print('%-25s n=%d dur %.1f  running %.1f  preempted/ready %.1f  blocked %.1f  cpus %s'%(name,len(D),st.mean(D),st.mean(R),st.mean(O),st.mean(W),sorted((k,round(v/sum(cp.values())*100)) for k,v in cp.items())))
# thread-level: priority contention. per CPU, which threads occupy
tot=collections.Counter()
for cpu,v in P.items():
    for s,e,t in v:
        if e>0: tot[(cpu,T.get(t,'other-proc' if t not in T else t) or str(t))]+=e-s
span=(max(F)[1]-F[0][0])
ph=sorted((s,e,t,n) for t in rec for s,e,d,n in Z.get(t,[]) if d==0 and n.startswith('title records phase'))
b62=[s for s,e,t,n in ph if 'phase 62' in n]
L=[]; 
for i in range(len(b62)-1):
    ins=[p for p in ph if b62[i]<=p[0]<b62[i+1]]
    li=[p for p in ins if 'phase 1: lighting' in p[3]]; p64=[p for p in ins if 'phase 64' in p[3]]
    if li and p64: L.append((li[0][1],p64[0][0],p64[0][1],b62[i],b62[i+1]))
R=collections.Counter(); 
tail=[(b-a)/1e6 for a,b,c,s0,s1 in L]; post=[(s1-c)/1e6 for a,b,c,s0,s1 in L]
print('lighting end -> phase64 start: mean %.1f median %.1f ms'%(st.mean(tail),st.median(tail)))
print('phase64 end -> next phase62: mean %.1f median %.1f'%(st.mean(post),st.median(post)))
rs=[runstats(18680,a,b) for a,b,c,s0,s1 in L]
print('18680 in tail: running %.1f ready %.1f blocked %.1f'%(st.mean(r[0] for r in rs)/1e6,st.mean(r[1] for r in rs)/1e6,st.mean(r[2] for r in rs)/1e6))
# zones on 18680 in tail
zc=collections.Counter()
for a,b,c,s0,s1 in L:
    for s,e,d,n in Z[18680]:
        if a<=s<b and e>0 and d==0: zc[n]+=e-s
for k,v in zc.most_common(6): print('  tail zone %-30s %.2f ms/frame'%(k,v/1e6/len(L)))
# who holds CPUs 0-7 during 18680's ready gaps in tail
occ=collections.Counter(); totg=0
Ps={c:[x[0] for x in v] for c,v in P.items()}
for a,b,c,s0,s1 in L:
    v=C[18680]; i=bisect.bisect_right(Cs[18680],a)
    while i<len(v) and v[i][0]<b:
        pe=v[i-1][1]; ps=v[i-1][6]; s=v[i][0]
        if ps==1 and s-pe>100000:
            totg+=s-pe
            for cpu in range(12):
                pv=P.get(cpu,[]); j=bisect.bisect_right(Ps[cpu],pe)-1
                while 0<=j<len(pv) and pv[j][0]<s:
                    ov=min(pv[j][1],s)-max(pv[j][0],pe)
                    if ov>0: occ[(cpu<8, T.get(pv[j][2],'other process') or 'tid %d'%pv[j][2])]+=ov
                    j+=1
        i+=1
print('ready gaps total %.1f ms/frame; occupants of CPUs (P-core?, thread):'%(totg/1e6/len(L)))
for k,v in occ.most_common(15): print('  %5.2f ms/frame  %s'%(v/1e6/len(L),k))
