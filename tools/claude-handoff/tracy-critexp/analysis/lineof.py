import re,sys,bisect,pickle,os
if not os.path.exists('/home/user/sym/lines.pkl'):
    entries=[]; f=None
    for l in open('/home/user/sym/lines.txt'):
        if l.startswith('/') or re.match(r'^[A-Za-z]:',l): f=l.split(' (SHA')[0].strip(); continue
        for m in re.finditer(r'(\d+) ([0-9A-F]{8}) ',l):
            if f and l.startswith('   '): entries.append((int(m.group(2),16),int(m.group(1)),f))
    entries.sort(); pickle.dump(entries,open('/home/user/sym/lines.pkl','wb'))
entries=pickle.load(open('/home/user/sym/lines.pkl','rb')); ks=[e[0] for e in entries]
print(len(entries))
for a in sys.argv[1:]:
    off=int(a,16)-0x1000; i=bisect.bisect_right(ks,off)-1
    print(a, entries[i][2].split('/larp/')[-1], entries[i][1], 'delta %x'%(off-entries[i][0]))
