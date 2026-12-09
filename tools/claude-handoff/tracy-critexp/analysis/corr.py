import pickle,bisect,statistics as st
T,F,Z,C,P=pickle.load(open('data.pkl','rb'))
rec=[t for t,n in T.items() if n=='title: records lists']
# phase zones depth0
ph=[]
for t in rec:
    for s,e,d,n in Z.get(t,[]):
        if d==0 and n.startswith('title records phase'): ph.append((s,e,t,n))
ph.sort()
# group by frames: phase 62 marks begin of frame draws
b62=[(s,e) for s,e,t,n in ph if n.startswith('title records phase 62')]
b64=[(s,e) for s,e,t,n in ph if n.startswith('title records phase 64')]
print(len(b62),len(b64))
rows=[]
for i in range(len(b62)-1):
    s0=b62[i][0]; s1=b62[i+1][0]
    inside=[p for p in ph if s0<=p[0]<s1]
    light=[p for p in inside if 'phase 1: lighting' in p[3]]
    ends=max(p[1] for p in inside if '62' not in p[3].split(':')[0] and '64' not in p[3].split(':')[0]) if inside else 0
    p64=[p for p in inside if 'phase 64' in p[3]]
    rows.append(((s1-s0)/1e6, sum(p[1]-p[0] for p in light)/1e6 if light else 0, (light[0][1]-s0)/1e6 if light else 0, (ends-s0)/1e6, (p64[0][0]-s0)/1e6 if p64 else 0, len(inside)))
import math
def corr(x,y):
    mx,my=st.mean(x),st.mean(y); return sum((a-mx)*(b-my) for a,b in zip(x,y))/math.sqrt(sum((a-mx)**2 for a in x)*sum((b-my)**2 for b in y))
cols=list(zip(*rows))
print('frame interval ms: median %.1f mean %.1f'%(st.median(cols[0]),st.mean(cols[0])))
for i,nm in enumerate(['lighting dur','lighting end rel','last phase end rel','phase64 start rel','nphases'],1):
    print('%-20s median %.1f  corr with frame %.2f'%(nm,st.median(cols[i]),corr(cols[0],cols[i])))
