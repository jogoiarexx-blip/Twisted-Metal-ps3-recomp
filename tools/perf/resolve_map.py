import re,sys,bisect
rows=[]
for l in open(sys.argv[1],errors='ignore'):
    m=re.match(r'\s*([0-9a-f]{4}):([0-9a-f]{8})\s+(\S+)\s+([0-9a-f]{16})',l)
    if m: rows.append((int(m.group(4),16),m.group(3)))
rows.sort(); ks=[r[0] for r in rows]
txt=sys.stdin.read() if len(sys.argv)<3 else ' '.join(sys.argv[2:])
def rep(m):
    a=0x140000000+int(m.group(1),16); i=bisect.bisect_right(ks,a)-1
    return '%s{%s+0x%x}'%(m.group(0),rows[i][1][:60],a-rows[i][0])
print(re.sub(r'exe\+0x([0-9A-Fa-f]+)',rep,txt))
