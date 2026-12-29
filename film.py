#!/usr/bin/env python3
"""Cuts the movie from a recording.

Usage: python3 film.py <recording> [<recording> ...] <movie.mp4>  (needs ffmpeg)

The recording contains movie.pas first, then all days in order (day 10 as
day10p1 and day10p2). What happens in between (browser, BASIC, ...) does not
matter: titles, intro and credits are found by the black pauses, the days by
their title bar, the end of a day by the time in the title bar.

Further recordings replace parts of the first one. What they contain follows
after a colon, in the order of the recording: take4.mov:movie,10b

A text file with the chapters for YouTube is written next to the movie.
"""
import math, os, re, subprocess, sys, tempfile
from concurrent.futures import ThreadPoolExecutor

HOLD = 5            # seconds that the final picture of a day stays
EXTRA = {'9': 7}    # a day keeps painting this long after the time appears
FAST = {}           # time lapse, factor per run, e.g. {'10b': 20}
RUNS = ['1', '2', '3', '4', '5', '6', '7', '8', '9', '10a', '10b', '11', '12']
FPS = 25
W, H = 128, 96      # size of the pictures for the search

*sources, target = sys.argv[1:]

def ffmpeg(*args):
    subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', *args], check=True)

def mean(b, r0, r1, c0, c1):
    return (sum(sum(b[r * W + c0:r * W + c1]) for r in range(r0, r1)) /
            ((r1 - r0) * (c1 - c0)))

def search(source):
    """State of each frame: 0 = black, 1 = day running, 2 = day finished, 3 = rest"""
    p = subprocess.Popen(
        ['ffmpeg', '-loglevel', 'error', '-i', source, '-an', '-vf',
         'fps=%d,scale=%d:%d:flags=area,format=gray' % (FPS, W, H),
         '-f', 'rawvideo', '-'], stdout=subprocess.PIPE)
    states = []
    while len(b := p.stdout.read(W * H)) == W * H:
        if (mean(b, 12, 14, 76, 92) < 25 and mean(b, 16, 17, 76, 92) > 120 and
                mean(b, 12, 14, 95, 108) > 50):
            states.append(2 if mean(b, 12, 14, 53, 72) > 25 else 1)
        else:
            states.append(0 if sum(b) < W * H else 3)
    # merge into sections (state, begin, end)
    parts, i = [], 0
    for j in range(1, len(states) + 1):
        if j == len(states) or states[j] != states[i]:
            if j - i > FPS // 2:
                parts.append((states[i], i / FPS, j / FPS))
            i = j
    return parts

movie, days = None, {}      # movie: (recording, black pauses)
for arg in sources:         # days: run -> (recording, begin, finished, end)
    source, _, content = arg.partition(':')
    content = content.split(',') if content else ['movie'] + RUNS
    runs = [c for c in content if c != 'movie']
    parts = search(source)
    found = [(source, a[1], b[1], b[2]) for a, b in zip(parts, parts[1:])
             if a[0] == 1 and b[0] == 2]
    if len(found) != len(runs):
        sys.exit('%s: %d runs found, %d expected: %s' %
                 (source, len(found), len(runs), found))
    days.update(zip(runs, found))
    if 'movie' in content:
        black = [p for p in parts if p[0] == 0 and (not found or p[1] < found[0][1])]
        if len(black) < 15:
            sys.exit('%s: only %d black pauses' % (source, len(black)))
        movie = source, black
film, black = movie

clips = []          # (name, recording, begin, duration, speed, still picture, sound)
def show(k):        # part between black pause k and k + 1
    return film, black[k][2] - 0.4, black[k + 1][1] - black[k][2] + 0.7

clips.append(('Vorspann', *show(0), 1, 0, True))
for name in RUNS:
    source, start, done, end = days[name]
    if name != '10b':
        clips.append(('Titel ' + name, *show(int(name.rstrip('a'))), 1, 0, False))
    hold = HOLD + EXTRA.get(name, 0)
    real = min(hold, end - done - 0.3)
    speed = FAST.get(name, 1)
    if speed > 1:
        clips.append(('Tag %s, %dx' % (name, speed), source, start + 0.04,
                      done - start - 0.04, speed, 0, False))
        start = done - 0.04
    clips.append(('Tag ' + name, source, start + 0.04, done - start - 0.04 + real, 1,
                  hold - real, False))
# The last line is so dark that it already counts as black, so go 2 seconds
# into the last black pause
start = black[13][2] - 0.4
clips.append(('Abspann', film, start, black[-1][1] + 2 - start, 1, 0, False))

tmp = tempfile.mkdtemp()
def render(k):
    name, source, start, length, speed, freeze, sound = clips[k]
    frames = round((length / speed + freeze) * FPS)
    total = frames / FPS
    vf = 'setpts=(PTS-STARTPTS)/%d,fps=%d' % (speed, FPS)
    if speed > 1:
        vf += (",drawtext=text='%dx':fontsize=56:fontcolor=white:box=1:"
               "boxcolor=black:boxborderw=14:x=w-tw-60:y=h-th-60" % speed)
    # hold the final picture; 1 s in reserve, -frames:v limits the length
    vf += ',tpad=stop_mode=clone:stop_duration=%.2f' % (freeze + 1)
    audio = ('[0:a]aresample=48000,pan=stereo|c0=c0|c1=c0,apad[a]' if sound
             else 'anullsrc=r=48000:cl=stereo[a]')
    out = os.path.join(tmp, '%02d.mov' % k)
    ffmpeg('-ss', '%.3f' % start, '-t', '%.3f' % length, '-i', source,
           '-filter_complex', '[0:v]%s[v];%s' % (vf, audio),
           '-map', '[v]', '-map', '[a]', '-t', '%.3f' % total,
           '-frames:v', str(frames),
           '-c:v', 'libx264', '-preset', 'veryfast', '-crf', '16',
           '-pix_fmt', 'yuv420p', '-video_track_timescale', '12800',
           '-c:a', 'pcm_s16le', out)
    return out, total

with ThreadPoolExecutor(4) as pool:
    done = list(pool.map(render, range(len(clips))))
at = 0
chapters = ';FFMETADATA1\n'
marks = [(0, 'Intro')]
here = os.path.dirname(os.path.abspath(__file__))
with open(os.path.join(here, 'titleprt.pas')) as f:      # names of the puzzles
    names = re.findall("'([^']*)'", re.search(r'Names:.*?;', f.read(), re.S)[0])
for clip, (_, total) in zip(clips, done):
    if clip[0].startswith('Titel'):
        day = int(clip[0][6:].rstrip('a'))
        marks.append((at, 'Day %d: %s' % (day, names[day - 1])))
    elif clip[0] == 'Abspann':
        marks.append((at, 'Credits'))
    print('%2d:%04.1f  %-12s %6.1f s' % (at // 60, at % 60, clip[0], total))
    at += total
print('%2d:%04.1f  end' % (at // 60, at % 60))
for (a, title), (b, _) in zip(marks, marks[1:] + [(at, '')]):
    chapters += ('[CHAPTER]\nTIMEBASE=1/1000\nSTART=%d\nEND=%d\ntitle=%s\n' %
                 (round(a * 1000), round(b * 1000), title))
with open(os.path.splitext(target)[0] + '.txt', 'w') as f:
    # rounded up, otherwise the end of the previous day flashes up
    f.writelines('%d:%02d %s\n' % (*divmod(math.ceil(a), 60), t) for a, t in marks)
with open(os.path.join(tmp, 'kapitel.txt'), 'w') as f:
    f.write(chapters)
with open(os.path.join(tmp, 'liste.txt'), 'w') as f:
    f.writelines("file '%s'\n" % out for out, _ in done)
ffmpeg('-f', 'concat', '-safe', '0', '-i', os.path.join(tmp, 'liste.txt'),
       '-i', os.path.join(tmp, 'kapitel.txt'), '-map', '0', '-map_metadata', '1',
       '-c:v', 'copy', '-c:a', 'aac', '-b:a', '160k', '-movflags', '+faststart',
       target)
for out, _ in done:
    os.remove(out)
