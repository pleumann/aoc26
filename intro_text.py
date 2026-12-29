"""Lettering for both title pictures (intro.py and intro_l2.py), so that it
stays in exactly the same place during the dissolve."""

# characters from the Spectrum ROM; the m is already bold, or it would clog up
FONT = {'N': '004262524a464200', 'S': '003c403c02423c00', 'X': '0042241818244200',
        'Z': '007e040810207e00', 'a': '000038043c443c00', 'c': '00001c2020201c00',
        'e': '0000384478403c00', 'm': '0000fedbdbdbdb00', 'n': '0000784444444400',
        'o': '0000384444443800', 'p': '0000784444784040', 'r': '00001c2020202000',
        't': '0010381010100c00', 'u': '0000444444443800', 'x': '0000442810284400'}

def draw(text, x, y, sx, sy):
    """Dots of the characters (bold, sx times wider, sy times higher), per character"""
    result = []
    for ch in text:
        if ch == ' ':
            x += 6 * sx
            continue
        dots = set()
        for j, b in enumerate(bytes.fromhex(FONT[ch])):
            if ch != 'm':
                b |= b >> 1
            for i in range(8):
                if b >> (7 - i) & 1:
                    dots |= {(x + i * sx + k, y + j * sy + l)
                             for k in range(sx) for l in range(sy)}
        result.append(dots)
        x += 8 * sx
    return result

SPECTRUM = draw('on a ZX Spectrum', 3, 104, 1, 2)      # in both pictures
NEXT = draw('Next', 16, 121, 2, 2)                     # only on Layer 2
for i in (1, 2):                         # e and x a bit to the right
    NEXT[i] = {(x + 2, y) for x, y in NEXT[i]}
