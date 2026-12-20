# The title screen ('SSS Loadng'): pixels and palette as they sit in a
# screen page pair (shown from pages 18-19 at start up, before the mask goes
# there).
import sys
sys.path.insert(0, '/home/claude/sss')
src = open('/home/claude/sss/prep3.py').read().split('\n')
exec('\n'.join(src[:34]))
F = files('/mnt/user-data/attachments/95e65b72-9793-512c-8fce-01c6c4cec105/b45944ff-Sam_Super_Sprint_Graphics.mgt')
open('/home/claude/sss/titlepic.bin', 'wb').write(F['SSS Loadng'][:24592])
open('/home/claude/sss/titlepal.bin', 'wb').write(F['SSS Loadng'][24576:24592])
import lz
_tl = lz.compress(F['SSS Loadng'][:24576])
open('/home/claude/sss/titlelz.bin', 'wb').write(_tl)
open('/home/claude/sss/titlelz.inc', 'w').write(f'TITLELZLEN equ {len(_tl)}\n')
print('title packed', len(_tl))
print('title picture', len(F['SSS Loadng'][:24592]))
