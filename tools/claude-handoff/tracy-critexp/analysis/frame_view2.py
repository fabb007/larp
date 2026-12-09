import pickle,sys
T,F,Z,C,P=pickle.load(open('data.pkl','rb'))
fi=int(sys.argv[1]); a,b=F[fi]; print('frame',fi,(b-a)/1e6,'ms')
skip=('dstorage','idle','wait: the card','relay:','land:','larp-copy','copy_send','host call')
for tid,zs in Z.items():
    rows=[z for z in zs if z[2]<=int(sys.argv[2]) and z[1]>a and z[0]<b and (z[1]-z[0])>float(sys.argv[3])*1e6 and not z[3].startswith(skip)]
    if not rows: continue
    print('==',tid,T.get(tid,'?'))
    for s,e,d,n in rows: print('   %s%7.2f..%7.2f (%6.2f) %s'%('  '*d,(s-a)/1e6,(e-a)/1e6,(e-s)/1e6,n))
