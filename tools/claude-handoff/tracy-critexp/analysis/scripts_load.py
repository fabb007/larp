import sys, bisect, collections, pickle
T={}; F=[]; Z=collections.defaultdict(list); C=collections.defaultdict(list); P=collections.defaultdict(list)
for line in open(sys.argv[1]):
    k=line[0]
    if k=='S': continue
    p=line.rstrip('\n').split(' ')
    if k=='Z': Z[int(p[1])].append((int(p[3]),int(p[4]),int(p[2]),' '.join(p[5:])))
    elif k=='C': C[int(p[1])].append(tuple(int(x) for x in p[2:]))
    elif k=='P': P[int(p[1])].append((int(p[2]),int(p[3]),int(p[4])))
    elif k=='T': T[int(p[1])]=' '.join(p[4:])
    elif k=='F' and p[1]=='title': F.append((int(p[-2]),int(p[-1])))
for d in (Z,C,P):
    for v in d.values(): v.sort()
pickle.dump((T,F,dict(Z),dict(C),dict(P)),open(sys.argv[2],'wb'))
