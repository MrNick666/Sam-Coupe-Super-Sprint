"""Build a SAM Coupe MGT disk: MasterDOS (copied from a source disk) + our files."""
import sys
def off(t,s): return (((t&127)*2+(1 if t>=128 else 0))*10+(s-1))*512
class Disk:
    def __init__(self, dos_src):
        self.d=bytearray(819200); src=open(dos_src,'rb').read()
        self.used=set(); self.nent=0
        # copy the DOS file (first dir entry) verbatim
        ent=src[off(0,1):off(0,1)+256]; t,s=ent[13],ent[14]; secs=[]
        while t or s: secs.append((t,s)); o=off(t,s); t,s=src[o+510],src[o+511]
        for (t,s) in secs: self.d[off(t,s):off(t,s)+512]=src[off(t,s):off(t,s)+512]; self.used.add((t,s))
        self.d[off(0,1):off(0,1)+256]=ent; self.nent=1
    def free_secs(self):
        for t in list(range(4,80))+list(range(128,208)):
            for s in range(1,11):
                if (t,s) not in self.used: yield (t,s)
    def add(self, name, ftype, hdr9, data, entry_tail):
        blob=bytes(hdr9)+bytes(data); n=(len(blob)+509)//510
        gen=self.free_secs(); secs=[next(gen) for _ in range(n)]
        for i,(t,s) in enumerate(secs):
            o=off(t,s); chunk=blob[i*510:(i+1)*510]; self.d[o:o+len(chunk)]=chunk
            nt,ns=secs[i+1] if i+1<n else (0,0); self.d[o+510]=nt; self.d[o+511]=ns
            self.used.add((t,s))
        e=bytearray(256); e[0]=ftype; e[1:11]=name.ljust(10).encode()[:10]
        e[11]=n>>8; e[12]=n&255; e[13],e[14]=secs[0]
        for (t,s) in secs:   # sector address map, bit per sector starting track 4
            idx=((t&127)-4 + (80 if t>=128 else 0)) if t<128 else (t-128+76)  # side1 tracks follow side0
            if t<128: idx=(t-4)*10+(s-1)
            else: idx=(76+(t-128))*10+(s-1)
            e[15+idx//8]|=1<<(idx%8)
        for k,v in entry_tail.items(): e[k]=v
        eo=off(self.nent//20,(self.nent%20)//2+1)+(self.nent%2)*256
        self.d[eo:eo+256]=e; self.nent+=1
    def add_code(self, name, data, page, offset=0x8000, exec_page=None, exec_off=None):
        L=len(data); pages, mod = L//16384, L%16384
        hdr=[19, mod&255, mod>>8, offset&255, offset>>8, 0xff,0xff, pages, 0x60|page]
        tail={0xEC:0x60|page, 0xED:offset&255, 0xEE:offset>>8, 0xEF:pages, 0xF0:mod&255, 0xF1:mod>>8,
              0xF2:0xff, 0xF3:0xff, 0xF4:0xff}
        if exec_page is not None:
            tail[0xF2]=exec_page; tail[0xF3]=exec_off&255; tail[0xF4]=exec_off>>8
        for k in range(0xDC,0xE7): tail[k]=0x20
        tail[0xE7]=0xff
        self.add(name,19,hdr,data,tail)
    def save(self,p): open(p,'wb').write(self.d)
