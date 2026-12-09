import re,sys,statistics as st,glob,os
pat=re.compile(r'larp_gpu::host.*?: ([\d.]+) fps, ([\d.]+) ms/frame \(([\d.]+) ms preparing.*?([\d]+) draws/frame.*?about (\d+)% busy')
d='/mnt/user-data/uploads/Larp cfn/logs/'
print('%-16s %4s %6s %6s %6s %6s %7s %6s %5s'%('teste','n','fps_m','fps_md','ms_p95','ms_p99','prep','draws','gpu%'))
for name in sys.argv[1:]:
    rows=[]
    for l in open(d+'play-%s.log'%name,errors='replace'):
        l=re.sub(r'\x1b\[[0-9;]*m','',l); m=pat.search(l)
        if m and int(m.group(4))>3000: rows.append(tuple(float(x) for x in m.groups()))
    if not rows: print(name,'sem amostras'); continue
    fps=[r[0] for r in rows]; ms=sorted(r[1] for r in rows)
    p95=ms[min(len(ms)-1,int(0.95*len(ms)))]; p99=ms[min(len(ms)-1,int(0.99*len(ms)))]
    print('%-16s %4d %6.1f %6.1f %6.1f %6.1f %7.1f %6.0f %5.0f'%(name,len(rows),st.mean(fps),st.median(fps),p95,p99,st.mean(r[2] for r in rows),st.mean(r[3] for r in rows),st.mean(r[4] for r in rows)))
