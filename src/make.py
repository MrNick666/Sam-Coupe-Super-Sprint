# Build the game disk: python3 make.py
#   -> SuperSprint6.mgt (SAMDOS plus the CODE file SPRINT)
# Needs sjasmplus (on the PATH, or SJASMPLUS=/path/to/sjasmplus) and a disk
# image with SAMDOS on it (samdos.mgt here, or SAMDOS_DISK=/path/to/disk.mgt).
# The overlays are assembled with the main code, and the main code needs their
# sizes, so the build runs until they stop changing (two or three passes).
import subprocess, sys
subprocess.run([sys.executable, 'airswap.py'], check=True)
for n in range(6):
    r = subprocess.run([sys.executable, 'build7.py'] + sys.argv[1:], capture_output=True, text=True)
    out = r.stdout + r.stderr
    if r.returncode == 0:
        print(out.strip().splitlines()[-1]); break
    if 'build again' not in out:
        print(out); sys.exit(1)
else:
    print('did not settle'); sys.exit(1)
