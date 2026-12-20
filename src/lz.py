"""Simple byte LZ: control byte c<0x80 -> c+1 literals; c>=0x80 -> match len (c&0x7f)+3, offset 16-bit LE (1..65535)."""
def compress(data):
    out=bytearray(); i=0; n=len(data); lit=bytearray(); table={}
    def flush():
        nonlocal lit
        while lit:
            ch=lit[:128]; out.append(len(ch)-1); out.extend(ch); lit=lit[128:]
    def add(p):
        if p+3<=n:
            k=data[p:p+3]; table.setdefault(k,[]).append(p)
    while i<n:
        best=(0,0)
        if i+3<=n:
            for p in reversed(table.get(data[i:i+3],[])[-256:]):
                l=0
                while i+l<n and l<130 and data[p+l]==data[i+l]: l+=1
                if l>best[0]: best=(l,i-p)
                if l==130: break
        if best[0]>=3:
            flush(); out.append(0x80|(best[0]-3)); out+=bytes([best[1]&255,best[1]>>8])
            for k in range(best[0]): add(i+k)
            i+=best[0]
        else:
            lit.append(data[i]); add(i); i+=1
    flush(); return bytes(out)
def decompress(c,n):
    out=bytearray(); i=0
    while len(out)<n:
        b=c[i]; i+=1
        if b<0x80: out+=c[i:i+b+1]; i+=b+1
        else:
            l=(b&0x7f)+3; o=c[i]|(c[i+1]<<8); i+=2
            for _ in range(l): out.append(out[-o])
    return bytes(out)
