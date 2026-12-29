#!/usr/bin/env python3
"""Christmas carols for the three AY chips of the Next.

Usage: python3 music.py <output folder> [song ...]   (needs cc and ffmpeg)
       python3 music.py --reg <output folder>        (only the .reg files)

The voices are in ABC notation (quarter = 1, accidentals apply only to that
note). Songs have either four voices or a melody with chords ("Am*2" = two
quarters long), the accompaniment is then made according to "style". "verses"
describes the verses: h = second voice, b = bells, s = sleigh bells, 2 =
everything a whole tone higher. In addition there is a snowstorm from the noise
generators. The result is the register values of the chips, 50 times per
second, just as a player on the Next would write them. ay.c turns them into
sound.
Without song names, carols.m4a with all songs in a row is made, too, and the
register values carols.reg for carols.pas: each 128 bytes hold three frames of
3 * 14 registers, then the number of the song and a free byte. The songs added
later are in carols2 and carols3.
"""
import math, os, random, re, subprocess, sys, tempfile

CLOCK = 1773400
STEPS = {'C': 0, 'D': 2, 'E': 4, 'F': 5, 'G': 7, 'A': 9, 'B': 11}
KEYS = {'C': '', 'F': 'B', 'Bb': 'BE', 'G': 'F', 'D': 'FC', 'A': 'FCG'}

SONGS = {
    # Gustav Holst 1906 ("Cranham"), arranged after Douglas D. Anderson (public domain)
    'bleak': dict(key='F', bpm=76, verses=('', 'b'), voices=(
        'A3/ B/ c A | G2 F2 | G3/ A/ G D | G4 | A3/ B/ c A | G2 F2 | G A G3/ F/ | F4 |'
        'B3/ A/ B c | d d A2 | c A G F | G4 | A3/ B/ c A | G2 F2 | G A G3/ F/ | F4',
        'F3/ F/ F C | D2 D2 | D D D C | B,4 | C3/ F/ F C | D2 D2 | F F E3/ F/ | F4 |'
        'F3/ F/ F _E | D D F2 | F E D2 | E4 | C3/ F/ F C | D2 D2 | F2 E3/ F/ | F4',
        'C3/ C/ C F, | A,2 A,2 | G,3/ D,/ D, F, | F,2 E,2 | F,3/ C/ C F, | A,2 A,2 | D D B,3/ A,/ | A,4 |'
        'B,3/ C/ B, A, | B, B, A,2 | F, C B, A, | G,4 | F,3/ C/ C F, | A,2 A,2 | D2 B,3/ A,/ | A,4',
        'F,3/ G,/ A, F, | D,2 D,2 | B,,3/ C,/ B,, A,, | G,,2 C,2 | F,3/ G,/ A, F, | D,2 D,2 | B,, B,, C,3/ F,/ | F,4 |'
        'D,3/ F,/ D, C, | B,, B,, D,2 | A,,2 B,,2 | C,4 | F,3/ G,/ A, F, | D,2 D,2 | B,,2 C,3/ F,/ | F,4')),
    # James Lord Pierpont 1857
    'jingle': dict(key='G', bpm=168, verses=('s', 'hs', 'bs2'), style='march', melody=
        'D B A G | D3 D/ D/ | D B A G | E4 | E c B A | F4 | d d c A | B4 |'
        'D B A G | D4 | D B A G | E3 E | E c B A | d d d d | e d c A | G4 |'
        'B B B2 | B B B2 | B d G3/ A/ | B4 | c c c3/ c/ | c B B B/ B/ | B A A B | A2 d2 |'
        'B B B2 | B B B2 | B d G3/ A/ | B4 | c c c3/ c/ | c B B B/ B/ | d d c A | G4',
        chords='G*12 C*4 Am*4 D*4 D7*4 G*4 G*12 C*4 Am*4 D*4 D7*4 G*4 '
        'G*16 C*4 G*4 A7*4 D7*4 G*16 C*4 G*4 D7*4 G*4'),
    # Welsh, 16th century ("Nos Galan")
    'deck': dict(key='F', bpm=132, verses=('', 'h', 's', 'hb'), style='march', melody=
        'c3/ B/ A G | F G A F | G/ A/ B/ G/ A3/ G/ | F E F2 |'
        'c3/ B/ A G | F G A F | G/ A/ B/ G/ A3/ G/ | F E F2 |'
        'G3/ A/ B G | A3/ B/ c G | A/ =B/ c d/ e/ f | e d c2 |'
        'c3/ B/ A G | F G A F | d/ d/ d/ d/ c3/ B/ | A G F2',
        chords='F*8 C7*2 F*2 F*1 C7*1 F*2 F*8 C7*2 F*2 F*1 C7*1 F*2 '
        'C7*4 F*3 C7*1 F*2 Dm*2 C*1 G7*1 C*2 F*8 Bb*2 F*2 F*1 C7*1 F*2'),
    # folk tune, text 1824
    'tannenbaum': dict(key='G', bpm=88, verses=('', 'h', 'b'), style='waltz', melody=
        'D/ | G3/4 G/4 G A | B3/4 B/4 B3/ B/ | A/ B/ c F | A G z/ '
        'D/ | G3/4 G/4 G A | B3/4 B/4 B3/ B/ | A/ B/ c F | A G z/ '
        'd/ | d/ B/ e3/ d/ | d/ c/ c3/ c/ | c/ A/ d3/ c/ | c/ B/ B z/ '
        'D/ | G3/4 G/4 G A | B3/4 B/4 B3/ B/ | A/ B/ c F | A G z/',
        start=.5, chords='G*2 D*1 G*3 Am*2 D7*1 D7*1 G*2 G*2 D*1 G*3 Am*2 D7*1 D7*1 G*2 '
        'G*1 C*2 D7*3 D7*3 G*3 G*2 D*1 G*3 Am*2 D7*1 D7*1 G*2'),
    # English, 18th century, arranged after John Stainer 1871
    'rest': dict(key='G', bpm=126, verses=('', 's', 'b', 's'), voices=(
        'E | E B B A | G F E D | E F G A | B3 E | E B B A | G F E D | E F G A | B3 '
        'B | c A B c | d e B A | G E F G | A2 G A | B2 c B | B A G F | E2 G/ F/ E | A2 '
        'G A | B c d e | B A G F | E3',
        'E | E G F ^D | E D C B, | E ^D E E | ^D3 E | E G F ^D | E D C B, | E ^D E E | ^D3 '
        'E | E D D G | =F E D ^D | E ^C D G | F2 G D | D2 E D | G F E ^D | E2 B,/ B,/ ^C | D2 '
        'E F | G2 G G | G F E ^D | E3',
        'E, | G, E, F, B, | B, B, G, G, | G, B, B, E, | F,3 E, | G, E, F, B, | B, B, G, G, | G, B, B, E, | F,3 '
        '^G, | A, A, G, G, | G, G, G, F, | G, G, A, D | D C B, A, | G,2 G, G, | D C B, B, | G,2 G,/ G,/ G, | F, A, '
        'D C | B, G, D C | D C B, B, | G,3',
        'E, | E, E, ^D, B,, | E, B,, C, G,, | C, B,, E, C, | B,,3 E, | E, E, ^D, B,, | E, B,, C, G,, | C, B,, E, C, | B,,3 '
        'E, | A, F, G, C, | B,, C, G,, B,, | E, E, D, B,, | D,2 E, F, | G,2 C, G, | G,, A,, B,, B,, | E,2 E,/ E,/ E, | D, C, '
        'B,, A,, | G,, E, B,, C, | G,, A,, B,, B,, | E,3')),
    # English folk tune
    'wish': dict(key='G', bpm=150, verses=('', 'hs', 'b', 'hs2'), style='waltz', melody=
        'D | G G/ A/ G/ F/ | E E E | A A/ B/ A/ G/ | F D D | B B/ c/ B/ A/ | G E D/ D/ | E A F | G2 '
        'D | G G G | F2 F | G F E | D2 A | B A G | d D D/ D/ | E A F | G2 '
        'D | G G/ A/ G/ F/ | E E E | A A/ B/ A/ G/ | F D D | B B/ c/ B/ A/ | G E D/ D/ | E A F | G2',
        start=1, chords='G*3 C*3 A7*3 D*3 B7*3 Em*3 Am*2 D7*1 G*3 '
        'G*3 D*3 A7*3 D*3 G*3 D*3 Am*2 D7*1 G*3 G*3 C*3 A7*3 D*3 B7*3 Em*3 Am*2 D7*1 G*3'),
    # Franz Xaver Gruber 1818
    'stille': dict(key='D', bpm=70, verses=('', 'h', 'b'), style='flow', melody=
        'A3/4 B/4 A/ F3/ | A3/4 B/4 A/ F3/ | e3/4 ^d/4 e/ c3/ | d3/4 c/4 d/ A3/ |'
        'B B/ d3/4 c/4 B/ | A3/4 B/4 A/ F3/ | B B/ d3/4 c/4 B/ | A3/4 B/4 A/ F3/ |'
        'c3/4 c/4 c/ e3/4 d/4 c/ | d3/ f3/ | d3/4 A/4 F/ A3/4 G/4 E/ | D3',
        chords='D*6 A7*3 D*3 G*3 D*3 G*3 D*3 A7*3 D*3 D*1.5 A7*1.5 D*3'),
    # Friedrich Silcher 1842
    'jahre': dict(key='D', bpm=100, verses=('', 'h', 's', 'hb2'), style='march', melody=
        'A3/ B/ A G | F2 E2 | D E/ F/ G F | E4 | F A B A | d2 c B | A G/ F/ G A | F4',
        chords='D*3 A7*1 D*2 A7*2 D*2 G*1 D*1 A*4 D*2 G*1 D*1 Bm*2 A*1 Em*1 D*1 Em*1 A7*2 D*4'),
    # "O sanctissima", 18th century
    'froehliche': dict(key='C', bpm=100, verses=('', 'h', 'b', 'hb2'), style='march', melody=
        'G2 A2 | G3/ F/ E F | G2 A2 | G3/ F/ E F | G2 G2 | A2 B c | B2 A2 | G4 |'
        'D3/ E/ D E | F3/ G/ F2 | E3/ F/ E F | G3/ A/ G2 | c B A G | c A G F | E2 D2 | C4',
        chords='C*2 F*2 C*3 G7*1 C*2 F*2 C*3 G7*1 C*4 D7*2 G*2 G*2 D7*2 G*4 '
        'G7*4 G7*4 C*4 C*4 C*1 G*1 F*1 C*1 F*2 C*1 Dm*1 C*2 G7*2 C*4'),
    # Scottish, "Nehmt Abschied, Brueder" in German; as long as the credits
    'auld': dict(key='F', bpm=80, verses=('hb',), style='march', start=1, melody=
        'C | F3/ F/ F A | G3/ F/ G A | F3/ F/ A c | d3 d | c3/ A/ A F | G3/ F/ G A | F3/ D/ D C | F3 d |'
        'c3/ A/ A F | G3/ F/ G d | c3/ A/ A c | d3 d | c3/ A/ A F | G3/ F/ G A | F3/ D/ D C | F3',
        chords='F*4 C7*4 F*4 Bb*4 F*4 C7*4 Bb*2 C7*2 F*4 '
        'F*4 C7*3 Bb*1 F*4 Bb*4 F*4 C7*4 Bb*2 C7*2 F*4'),
    # "What Child Is This", 16th century
    'greensleeves': dict(key='C', bpm=126, verses=('', 'h', 'hb'), style='waltz', start=1, melody=
        'A | c2 d | e3/ f/ e | d2 B | G3/ A/ B | c2 A | A3/ ^G/ A | B2 ^G | E2 A |'
        'c2 d | e3/ f/ e | d2 B | G3/ A/ B | c3/ B/ A | ^G3/ ^F/ ^G | A3 | A3 |'
        'g3 | g3/ f/ e | d2 B | G3/ A/ B | c2 A | A3/ ^G/ A | B2 ^G | E3 |'
        'g3 | g3/ f/ e | d2 B | G3/ A/ B | c3/ B/ A | ^G3/ ^F/ ^G | A3 | A2',
        chords='Am*6 G*6 Am*6 E*5 Am*1 Am*6 G*6 Am*3 E*3 Am*6 '
        'C*6 G*6 Am*6 E*6 C*6 G*6 Am*3 E*3 Am*6'),
    # "Tempus adest floridum", 1582
    'wenceslas': dict(key='G', bpm=138, verses=('', 'h', 's', 'hb'), style='march', melody=
        'G G G A | G G D2 | E D E F | G2 G2 | G G G A | G G D2 | E D E F | G2 G2 |'
        'd c B A | B A G2 | E D E F | G2 G2 | D D E F | G G A2 | d c B A | G2 c2 | G4',
        chords='G*3 D*1 G*4 C*1 G*1 C*1 D*1 G*4 G*3 D*1 G*4 C*1 G*1 C*1 D*1 G*4 '
        'G*1 D7*1 G*1 D*1 G*1 D*1 G*2 C*1 G*1 C*1 D*1 G*4 G*2 C*1 D*1 G*2 D*2 '
        'G*1 D7*1 G*1 D*1 Em*2 C*2 G*4'),
}
# Order for the movie. carols.pas knows the titles in the same order
ORDER = ('jingle', 'jahre', 'deck', 'tannenbaum', 'wish', 'stille', 'rest',
         'froehliche', 'bleak', 'auld', 'sturm')
# addition, second file carols2.reg
ORDER2 = ('greensleeves', 'wenceslas')
ORDER3 = ('punk',)          # other version for the credits, carols3.reg
GAP = 75            # frames of silence between two songs

def parse(text, key):
    """List of (begin, duration, MIDI note), begin and duration in quarters"""
    notes, at = [], 0
    for acc, name, marks, num, slash, den in re.findall(
            r"([_^=]?)([A-Ga-gz])([,']*)(\d*)(/?)(\d*)", text):
        length = int(num or 1) / (int(den or 2) if slash else 1)
        if name != 'z':
            pitch = 60 + STEPS[name.upper()] + (12 if name.islower() else 0)
            pitch += 12 * (marks.count("'") - marks.count(','))
            if acc: pitch += {'_': -1, '^': 1, '=': 0}[acc]
            elif name.upper() in KEYS[key]:
                pitch += 1 if key in ('G', 'D', 'A') else -1
            notes.append((at, length, pitch))
        at += length
    return notes, at

def period(pitch):
    return CLOCK / 16 / (440 * 2 ** ((pitch - 69) / 12))

def harmony(text):
    """List of (begin, duration, root, notes) from the chords"""
    result, at = [], 0
    for name, flat, kind, length in re.findall(r'([A-G])(b?)(m?7?)\*([\d.]+)', text):
        root = (STEPS[name] - len(flat)) % 12
        tones = [root, (root + (3 if 'm' in kind else 4)) % 12, (root + 7) % 12]
        if '7' in kind: tones.append((root + 10) % 12)
        result.append((at, float(length), root, tones))
        at += float(length)
    return result, at

def accompany(song, melody, beats):
    """Second voice, two chord voices and bass for melody and chords"""
    chords, total = harmony(song['chords'])
    start = song.get('start', 0)
    if total != beats:
        sys.exit('chords %s quarters, melody %s' % (total, beats))
    def chord(at):                       # the pickup belongs to the last chord
        at = (at - start) % beats
        return next(c for c in chords if c[0] <= at < c[0] + c[1])
    def below(limit, tones, gap=0):
        return max(p for p in range(limit - 12 - gap, limit - gap) if p % 12 in tones)
    second = [(at, n, below(p, chord(at)[3], 2)) for at, n, p in melody]
    high, low, bass = [], [], []
    bar = 4 if song['style'] == 'march' else 3
    for i in range(round(beats * 2)):
        at = i / 2
        pos = (at - start) % bar
        _, _, root, tones = chord(at)
        top = below(65, tones)
        if song['style'] == 'flow':      # calm eighths, bass on 1 and 4
            wave = (below(57, tones), below(62, tones), top)
            (high if i % 2 else low).append((at, 1, wave[(0, 1, 2, 2, 1, 0)[i % 6]]))
            if pos in (0, 1.5): bass.append((at, 1.5, 36 + (root - 4) % 12 + 4))
        elif pos == int(pos):
            if pos == 0 or bar == 4 and pos == 2:
                tone = root if pos == 0 or chord(at - 2)[2] != root else (root + 7) % 12
                bass.append((at, 1.5 if bar == 4 else 2, 36 + (tone - 4) % 12 + 4))
            else:
                high.append((at, .5, top))
                low.append((at, .5, below(top, tones)))
    return second, high, low, bass

class Channel:
    """Plays notes on a channel: tone period and volume per frame"""
    def __init__(self, frames):
        self.tone, self.vol = [0] * frames, [0] * frames
        self.noise = False
    def note(self, start, length, pitch, peak, sustain, decay, vibrato=False):
        for f in range(max(1, length)):
            t = start + f
            if t >= len(self.vol): return
            v = max(sustain, peak - f // decay)
            if f == 0: v -= 2                            # soft attack
            if sustain:                                  # short gap
                v = min(v, sustain * (length - f) // 3 + 1)
            p = period(pitch)
            if vibrato and f > 14:
                p *= 1 + (0, .003, .004, .003, 0, -.003, -.004, -.003)[f % 8]
            self.tone[t], self.vol[t] = round(p), max(0, v)

def bells(parts, beats):
    """Eighths (time, note) from the harmony. Only notes that do not clash with
    any voice while the bell is sounding; low enough for the chip to still hit
    them exactly (F5 to E6)."""
    result, step = [], 0
    for i in range(round(beats * 2)):
        at = i / 2
        near = [n for p in parts for n in p if n[0] < at + .75 and n[0] + n[1] > at]
        chord = sorted({77 + (n[2] - 77) % 12 for n in near if n[0] <= at and
                        all((n[2] - m[2]) % 12 not in (1, 2, 10, 11) for m in near)})
        if chord:
            result.append((at, chord[(0, 1, 2, 1)[step % 4] % len(chord)]))
            step += 1
    return result

def arrange(song):
    if 'voices' in song:
        parts = [parse(v, song['key']) for v in song['voices']]
        beats = parts[0][1]
        if any(p[1] != beats for p in parts):
            sys.exit('voices of different length: %s' % [p[1] for p in parts])
        melody, second, third, bass = [p[0] for p in parts]
        harm = [melody, second, third, bass]
    else:
        melody, beats = parse(song['melody'], song['key'])
        second, high, low, bass = accompany(song, melody, beats)
        third = None
        chords, start = harmony(song['chords'])[0], song.get('start', 0)
        # for the bells: chords as sustained notes
        harm = [melody, [((c[0] + start) % beats, c[1], 48 + t) for c in chords for t in c[3][:3]]]
    beat = 60 * 50 / song['bpm']
    total = round(beats * beat * len(song['verses'])) + 100
    ch = [Channel(total) for _ in range(9)]
    ch[7].noise = True
    for verse, parts_on in enumerate(song['verses']):
        base = verse * beats
        up = 2 if '2' in parts_on else 0
        def play(c, notes, delay, *env):
            for at, length, pitch in notes:
                a = round((base + at) * beat)
                ch[c].note(a + delay, round((base + at + length) * beat) - a,
                           pitch + up, *env)
        play(0, melody, 0, 14, 11, 9, True)
        if third:                                        # four-part setting
            play(1, second, 0, 10, 8, 14)
            play(2, third, 0, 10, 8, 14)
            play(4, bass, 0, 13, 11, 12)
        else:                                            # accompaniment
            soft = song['style'] == 'flow'
            play(1, high, 0, 9 if soft else 10, 5 if soft else 7, 5)
            play(2, low, 0, 9 if soft else 10, 5 if soft else 7, 5)
            play(4, bass, 0, 13, 10, 6)
            if 'h' in parts_on: play(6, second, 0, 11, 9, 10)
        play(3, melody, 10, 9, 6, 9)                     # echo of the melody
        if 'b' in parts_on:                              # bells
            for i, (at, pitch) in enumerate(bells(harm, beats)):
                a = round((base + at) * beat)
                ch[5 + 3 * (i % 2)].note(a, round(max(beat, 33)), pitch + up, 11, 0, 3)
        if 's' in parts_on:                              # sleigh bells
            for i in range(round(beats * 2)):
                a = round((base + i / 2) * beat)
                ch[7].note(a, 8, 100, 6 if i % 2 else 8, 0, 1)
    dump = bytearray()
    for f in range(total):
        for chip in range(3):
            regs = [0] * 14
            regs[6], regs[7] = 2, 0x38                   # high noise, off at first
            for c in range(3):
                x = ch[3 * chip + c]
                if x.noise: regs[7] ^= 9 << c            # noise instead of tone
                regs[2 * c], regs[2 * c + 1] = x.tone[f] & 255, x.tone[f] >> 8
                regs[8 + c] = x.vol[f]
            dump += bytes(regs)
    return bytes(dump)

def storm(seconds=80):
    """Snowstorm: noise on all nine channels, each chip at another pitch"""
    rnd = random.Random(24)
    def wave(*periods):                     # slow variation around 0, about -1..1
        w = [(p * rnd.uniform(0.85, 1.15), rnd.uniform(0, 2 * math.pi)) for p in periods]
        return lambda t: sum(math.sin(2 * math.pi * t / p + q) for p, q in w) / len(w) ** 0.5
    gust = wave(17, 9.5, 5.3)               # the gusts hit all chips
    # pitch (31 = dull), how far the gusts raise it, volume, strength of the gusts
    chips = [(29, 3, 10, 1.5), (18, 6, 9, 2.5), (8, 4, 5, 3)]
    pitch = [wave(7, 3.1) for _ in chips]
    level = [[wave(6, 2.7, 1.3) for _ in range(3)] for _ in chips]
    dump = bytearray()
    for f in range(seconds * 50):
        t = f / 50
        for k, (period, bend, vol, power) in enumerate(chips):
            regs = [0] * 14
            regs[6] = min(max(round(period - bend * gust(t) + pitch[k](t)), 1), 31)
            regs[7] = 0x07                                # noise only
            for c in range(3):
                x = vol + power * gust(t) + 1.2 * level[k][c](t)
                regs[8 + c] = min(max(round(x), 1), 15)
            dump += bytes(regs)
    return bytes(dump)

def punk():
    """Auld Lang Syne, calm at first, then loud"""
    song = SONGS['auld']
    BPM = 176

    # first half calm
    text = song['melody']; cut = text.index('F3 d |') + 2
    calm = dict(song, melody=text[:cut], chords='F*4 C7*4 F*4 Bb*4 F*4 C7*4 Bb*2 C7*2 F*4', bpm=84)
    quiet = arrange(calm)
    quiet = quiet[:42 * round(32 * 3000 / 84 + 5)]

    # then loud
    melody, beats = parse(text, song['key'])
    chords, _ = harmony(song['chords'])
    beat = 3000 / BPM
    count = 3                                  # three beats of count-in, the pickup on 4
    total = round((count + beats) * beat) + 130
    ch = [Channel(total) for _ in range(9)]
    noise = [2] * total                        # pitch of the noise
    at = lambda b: round((count + b) * beat)
    def hit(f, pitch, vol, decay, length):
        for i in range(length):
            if f + i < total: noise[f + i] = pitch
        ch[7].note(f, length, 60, vol, 0, decay)
    def kick(f):
        for i, p in enumerate((400, 700, 1100, 1600, 2200)):
            if f + i < total:
                ch[8].tone[f + i], ch[8].vol[f + i] = p, 15 - 2 * i
    def guitars(f, n, root, peak, sus, decay):
        p = 48 + root
        for c, q in ((0, p), (2, p + 7), (3, p + 12), (5, p + 7)):
            ch[c].note(f, n, q, peak, sus, decay)
            if c in (3, 5):                    # second guitar slightly out of tune
                for i in range(f, min(f + n, total)): ch[c].tone[i] += 1 + (c == 5)
        ch[4].note(f, n, 36 + root, 14, max(sus, 1), decay)
    for b in range(count): hit(round(b * beat), 1, 13, 1, 4)      # drum sticks
    hit(at(0), 8, 13, 2, 8); hit(at(.5), 8, 14, 2, 8)             # pickup on the snare
    for a, n, p in melody:
        f = at(a); L = at(a + n) - f
        ch[1].note(f, L, p + 12, 14, 12, 8, True)
        ch[6].note(f, L, p, 13, 11, 8, True)
    for i in range(round(beats * 2) - 2):      # eighths from the first full bar
        b = 1 + i / 2; f = at(b); n = at(b + .5) - f
        c = next(c for c in chords if c[0] <= b - 1 < c[0] + c[1])
        guitars(f, n, c[2], 12, 9, 2)
        e = i % 8
        fill = i >= 56 and i % 64 in (60, 61, 62, 63)
        if i % 64 == 0: hit(f, 5, 15, 2, n)    # cymbal
        elif fill or e in (2, 6): hit(f, 9, 15, 1, n)
        else: hit(f, 1, 9, 2, n)
        if e in (0, 4, 5): kick(f)
    f = at(beats)                               # final chord
    guitars(f, 125, 5, 13, 1, 11)
    for c, p in ((1, 77), (6, 69)): ch[c].note(f, 125, p, 14, 1, 10, True)
    hit(f, 5, 15, 7, 110); kick(f)
    loud = bytearray()
    for f in range(total):
        for chip in range(3):
            r = [0] * 14
            r[6] = noise[f]; r[7] = 0x38
            for c in range(3):
                x = ch[3 * chip + c]
                if 3 * chip + c == 7: r[7] ^= 9 << c
                r[2 * c], r[2 * c + 1] = x.tone[f] & 255, x.tone[f] >> 8
                r[8 + c] = min(15, max(0, x.vol[f]))
            loud += bytes(r)
    return quiet + bytes(loud)

def make(name):
    if name == 'punk': return punk()
    return storm() if name == 'sturm' else arrange(SONGS[name])

def sound(player, dump, target):
    raw = subprocess.run([player], input=dump, capture_output=True, check=True).stdout
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-f', 's16le', '-ar', '48000',
                    '-ac', '2', '-i', '-', '-c:a', 'aac', '-b:a', '160k', target],
                   input=raw, check=True)
    print('%s: %.1f s' % (target, len(raw) / 192000))

if __name__ == '__main__':
    reg = sys.argv[1] == '--reg'
    out, names = sys.argv[2 if reg else 1], sys.argv[2:] if not reg else []
    here = os.path.dirname(os.path.abspath(__file__))
    os.makedirs(out, exist_ok=True)
    with tempfile.TemporaryDirectory() as tmp:
        player = os.path.join(tmp, 'ay')
        if not reg: subprocess.run(['cc', '-O2', '-o', player, os.path.join(here, 'ay.c'), '-lm'], check=True)
        for name in names:
            sound(player, make(name), os.path.join(out, name + '.m4a'))
        # the song numbers continue over all files
        for title, order, first in (('carols', ORDER, 1),
                                    ('carols2', ORDER2, len(ORDER) + 1),
                                    ('carols3', ORDER3, len(ORDER + ORDER2) + 1)):
            if names:
                break
            everything, blocks, at = b'', b'', 0
            for number, name in enumerate(order, first):
                dump = make(name) + bytes(42 * GAP)
                dump += bytes(-len(dump) % 126)
                print('%2d:%04.1f %s' % (at // 60, at % 60, name))
                at += len(dump) / 42 / 50
                everything += dump
                for i in range(0, len(dump), 126):
                    blocks += dump[i:i + 126] + bytes((number, 0))
            with open(os.path.join(out, title + '.reg'), 'wb') as f:
                f.write(blocks)
            if not reg: sound(player, everything, os.path.join(out, title + '.m4a'))
