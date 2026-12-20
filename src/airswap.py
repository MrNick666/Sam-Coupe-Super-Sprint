# The cars' grid slots against their routes: on tracks 2, 7 and 8 (the start
# heading right) cars 0 and 2 sit on the left of the road and 1 and 3 on the
# right, but routeprep.py gave car 2 the right-hand line and cars 1 and 3
# left-hand ones - so off the line they drove across each other. Swap the
# routes there (0 <-> 1, 2 <-> 3) so every car keeps to its own side.
# airoutes_orig.bin (routeprep.py's output) -> airoutes.bin
d = bytearray(open('airoutes_orig.bin', 'rb').read())
for t in (2, 7, 8):
    for a, b in ((0, 1), (2, 3)):
        i, j = 2 * ((t - 1) * 4 + a), 2 * ((t - 1) * 4 + b)
        d[i:i+2], d[j:j+2] = d[j:j+2], d[i:i+2]
open('airoutes.bin', 'wb').write(d)
print('routes swapped on tracks 2, 7, 8')
