import subprocess, sys
import os as _os
SJ=_os.environ.get('SJASMPLUS','sjasmplus')   # (the sjasmplus assembler)
# a disk with SAMDOS on it (its DOS is copied onto the new disk)
DOSDISK=_os.environ.get('SAMDOS_DISK','samdos.mgt')
import os; sys.path.insert(0,os.getcwd())
from mkdisk import Disk
tl=__import__('os').path.getsize('tracks.bin')
t=subprocess.run([SJ,'--nologo','--raw=twcode.bin','twcode.asm'],capture_output=True,text=True); assert t.returncode==0, t.stdout
tw=open('twcode.bin','rb').read(); o=32768+tl
bx=open('bgx.bin','rb').read(); o2=o+len(tw)
sx=open('scrx.bin','rb').read(); o3=o2+len(bx)
def pad(x,n): return x+bytes(n-len(x))
mx=open('mx.bin','rb').read()   # (taken from the last disk)
assert len(mx)==0x900, len(mx)
o4=o3+len(sx)
import os, lz
def rd(f): return open(f,'rb').read() if os.path.exists(f) else b''
# the rest of the disk image, in order: (equate prefix, data)
wl=rd('winlz.bin'); ul=rd('upglz.bin')   # (packed pictures taken from the last disk)
assert len(wl)<=9700 and len(ul)<=9700   # (staged in gatebuf/workbuf)
parts=[('WINLZ',wl),('RESXSRC',rd('resx.bin')),('UPGLZ',ul),('UPGXSRC',rd('upgx.bin')),
       ('SCRNSRC',rd('screens.bin')),('SELLZ',rd('selpic.lz')),('SELXSRC',rd('selx.bin')),('SELOSRC',rd('select.bin')),
       ('MENULZ',rd('menupic.lz')),('MENUO',rd('menu.bin'))]
# these go after music bank B (copied to pages 0-1 at start up)
partsB=[('JOINLZ',rd('joinpic.lz')),('JOINO',rd('join.bin'))]
eq=''; oo=o4      # (the physics tables go straight into the mask page, below)
for nm,dat in parts:
    eq+=f'{nm}PAGE equ {2+oo//16384}\n{nm}OFF equ {oo%16384}\n{nm}LEN equ {max(len(dat),1)}\n'; oo+=len(dat)
mb=len(rd('music_b.bin'))
for nm,dat in partsB:
    eq+=f'{nm}PAGE equ {mb//16384}\n{nm}OFF equ {mb%16384}\n{nm}LEN equ {max(len(dat),1)}\n'; mb+=len(dat)
assert mb<=32768, ('pages 0-1 full', mb)
eq+=f'BANKBLEN equ {mb}\n'
eq+=f'SCRNLEN equ {max(len(rd("screens.bin")),1)}\nSELOLEN equ {max(len(rd("select.bin")),1)}\n'
eq+=f'HISCLEN equ {max(len(rd("hisc.bin")),1)}\nHISCSRCPAGE equ 20\n'
eq+=f'INITLEN equ {max(len(rd("init.bin")),1)}\n'
golz=lz.compress(open('gopic.bin','rb').read()[:24592]); gotb=rd('gotimes.bin'); assert len(golz)+len(gotb)<=len(wl)
eq+=f'GOLZLEN equ {len(golz)}\nGOTLEN equ {max(len(gotb),1)}\n'
covb=rd('cover.bin'); eq+=f'COVLEN equ {max(len(covb),1)}\nCOVSRC equ {0x2200+len(golz)+len(gotb)}\n'
cov2b=rd('cover2.bin'); eq+=f'COV2LEN equ {max(len(cov2b),1)}\n'
upb=rd('upper.bin'); eq+=f'UPLEN equ {max(len(upb),1)}\n'
open('twloc.inc','w').write(f'TWPAGE equ {2+o//16384}\nTWOFF equ {o%16384}\nTWLEN equ {len(tw)}\nBGXPAGE equ {2+o2//16384}\nBGXOFF equ {o2%16384}\nSCRXPAGE equ {2+o3//16384}\nSCRXOFF equ {o3%16384}\nMASKXPAGE equ {2+o4//16384}\nMASKXOFF equ {o4%16384}\nMASKXLEN equ {len(mx)}\nMUSBSRCPAGE equ 16\n'+eq)
VAR=sys.argv[1] if len(sys.argv)>1 else None; DEFS=[f'-D{d}' for d in sys.argv[2:]]
cn=f'code_{VAR}.bin' if VAR else 'code6.bin'
r=subprocess.run([SJ,'--nologo','--msg=war']+DEFS+[f'--raw={cn}','--lst=sprint6.lst' if not VAR else '--lst=var.lst',f'--sym=sym_{VAR}.sym' if VAR else '--sym=sprint6.sym','sprint6.asm'],capture_output=True,text=True)
print(r.stdout+r.stderr)
if r.returncode: sys.exit(1)
code=open(cn,'rb').read()[:32768]
for nm,dat in parts:
    if nm in ('SCRNSRC','SELOSRC','MENUO'):
        f={'SCRNSRC':'screens.bin','SELOSRC':'select.bin','MENUO':'menu.bin','JOINO':'join.bin'}[nm]
        assert rd(f)==dat, f+' changed: build again'
blob=code+open('tracks.bin','rb').read()+tw+bx+sx+b''.join(d_ for _,d_ in parts)
assert rd('join.bin')==partsB[1][1], 'join.bin changed: build again'
assert len(blob)<=12*16384, ('data reaches the music pages', len(blob))
blob+=bytes(12*16384-len(blob))+open('music_a.bin','rb').read()   # pages 14-15 (stays)
blob+=bytes(14*16384-len(blob))+open('music_b.bin','rb').read()+b''.join(d_ for _,d_ in partsB)   # pages 16-17 (moved to 0-1)
# pages 18-19 (the mask page later): the title picture, shown at start up,
# and the computer cars' routes in the spare top (AIRT)
blob+=bytes(16*16384-len(blob))+open('titlepic.bin','rb').read()[:24576]+mx   # (tables at E000: walltab..)
blob+=bytes(16*16384+0x6900-len(blob))+open('airoutes.bin','rb').read()
# the high score overlay, loaded into page 20 (free at start up) and moved
# from there to the spare top of the upgrade picture's pages
blob+=bytes(18*16384-len(blob))+open('hisc.bin','rb').read()
assert len(open('hisc.bin','rb').read()) <= 0x2000
blob+=bytes(18*16384+0x2000-len(blob))+open('init.bin','rb').read()   # (start-up code)
assert len(open('init.bin','rb').read())<=0x200
blob+=bytes(18*16384+0x2200-len(blob))+golz+gotb   # (moved over the winner's packed picture)
blob+=covb+cov2b   # (the bridge cover code, copied to both screens at start up)
assert 0x2200+len(golz)+len(gotb)+len(covb)+len(cov2b) <= 16384
# the results page's top module loaded straight into place (RESPAGE 0xFA00:
# page 21, 0x3A00 in)
blob+=bytes(19*16384+0x3A00-len(blob))+upb
assert 0xFA00+len(upb) <= 0x10000
# the title packed (for ESCAPE back to it) in the spare top of the winner's
# page pair (22-23, above its picture)
blob+=bytes(20*16384+0x6010-len(blob))+open('titlelz.bin','rb').read()
assert len(blob)<=22*16384, len(blob)
d=Disk(DOSDISK)
if VAR:   # (test disks: auto-run, for the emulator scripts)
    d.add_code('AUTO',blob,page=2,exec_page=2,exec_off=0x8000)
else:     # the game: a plain code file for the user's own loader -
          #  LOAD "SPRINT" CODE then CALL 49152 (page 2, run from its start)
    d.add_code('SPRINT',blob,page=2)
d.save(f'T_{VAR}.mgt' if VAR else 'SuperSprint6.mgt'); print('blob',len(blob))
