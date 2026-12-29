#!/usr/bin/env python3
"""Puts the Christmas carols under the finished movie.

Usage: python3 filmmusik.py <movie.mp4> <songs> <songs2> [<songs3>] <new movie.mp4>
(needs ffmpeg)

<songs> and <songs2> are recordings of carols.pas (keys 1 and 2) or carols.m4a
and carols2.m4a from music.py. The songs in them are found by the pauses, the
days in the movie by the chapters. With <songs3> (key 3, carols3) the credits
get the punk version. The picture is copied unchanged.
"""
import re, subprocess, sys
from music import ORDER, ORDER2, ORDER3

# From day, to day (13 = credits), songs. Short days get the snowstorm.
PLAN = [
    (1, 2, ['sturm']),
    (3, 4, ['jingle']),
    (5, 6, ['sturm']),
    (7, 8, ['jahre']),
    (9, 9, ['deck']),
    (10, 10, ['wish', 'tannenbaum', 'greensleeves', 'wenceslas', 'stille', 'rest']),
    (11, 11, ['sturm']),
    (12, 12, ['froehliche', 'bleak']),
    (13, 13, ['auld']),
]
LEVEL = -21         # average volume of the songs in dB
STORM = -30         # and that of the storm
PUNK = -18.5        # this makes the calm beginning as loud as the other songs

film, *carols, target = sys.argv[1:]
if len(carols) == 3:
    PLAN[-1] = (13, 13, ['punk'])

def report(*args):
    p = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', *args, '-f', 'null', '-'],
                       capture_output=True, text=True, check=True)
    return p.stderr

def find(source, order):
    """Song -> (begin, end): pauses from 1 second, below 30 seconds it is no song"""
    log = report('-i', source, '-vn', '-af', 'silencedetect=noise=-50dB:d=1')
    short = report('-i', source, '-vn', '-af', 'silencedetect=noise=-70dB:d=0.05')
    short = [float(x) for x in re.findall(r'silence_end: ([\d.]+)', short)]
    h, m, s = re.search(r'Duration: (\d+):(\d+):([\d.]+)', log).groups()
    end = int(h) * 3600 + int(m) * 60 + float(s)
    starts = [0.0] + [float(x) for x in re.findall(r'silence_end: ([\d.]+)', log)]
    stops = [float(x) for x in re.findall(r'silence_start: (-?[\d.]+)', log)] + [end]
    songs = []
    for a in starts:
        b = min((x for x in stops if x > a), default=end)
        if b - a > 30:
            # if there is a click when the player starts, begin after the click
            click = [x for x in short if a + 0.05 < x < a + 0.5]
            songs.append((max(click) - 0.01 if click else max(a - 0.05, 0), b + 0.3))
    if len(songs) != len(order):
        sys.exit('%s: %d songs found, %d expected: %s' % (source, len(songs), len(order), songs))
    return dict(zip(order, songs))

def mean(source, a, b):
    log = report('-ss', str(a), '-t', str(b - a), '-i', source, '-vn', '-af', 'volumedetect')
    return float(re.search(r'mean_volume: (-?[\d.]+)', log)[1])

songs = {}          # song -> (number of the recording, gain, begin, end)
for k, (source, order) in enumerate(zip(carols, (ORDER, ORDER2, ORDER3)), 1):
    found = find(source, order)
    storm = found.pop('sturm', None)
    if storm:
        songs['sturm'] = k, STORM - mean(source, *storm), *storm
    spans = list(found.values())
    gain = (PUNK if 'punk' in found else LEVEL) - mean(source, spans[0][0], spans[-1][1])
    for name, span in found.items():
        songs[name] = k, gain, *span

p = subprocess.run(['ffprobe', '-v', 'error', '-show_entries', 'chapter=start_time,end_time',
                    '-of', 'csv=p=0', film], capture_output=True, text=True, check=True)
chapters = [[float(x) for x in line.split(',')[:2]] for line in p.stdout.split()]
if len(chapters) != 14:
    sys.exit('%d chapters instead of 14' % len(chapters))

graph, labels = [], '[0:a]'
for first, last, names in PLAN:
    at, stop = chapters[first][0], chapters[last][1]
    if names == ['sturm']:                  # cut to length, fade in and out
        source, gain, a, b = songs['sturm']
        length = stop - at
        if length > b - a - 2:
            sys.exit('storm too short for day %d-%d' % (first, last))
        print('%2d:%04.1f - %2d:%04.1f  sturm' % (*divmod(at, 60), *divmod(stop, 60)))
        k = len(graph)
        graph.append('[%d:a]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,aresample=48000,'
                     'aformat=channel_layouts=stereo,volume=%.1fdB,afade=d=2,'
                     'afade=out:st=%.3f:d=2,adelay=%d:all=1[m%d]' %
                     (source, a + 1, a + 1 + length, gain, length - 2,
                      round(at * 1000), k))
        labels += '[m%d]' % k
        continue
    free = stop - at - sum(songs[n][3] - songs[n][2] for n in names)
    if free < 0:
        sys.exit('Day %d-%d: songs %.1f s too long' % (first, last, -free))
    pause = free / len(names)
    if last == 13:                          # end together with the last lines
        at += max(free - 2, 0)
    for name in names:
        source, gain, a, b = songs[name]
        print('%2d:%04.1f - %2d:%04.1f  %s' % (*divmod(at, 60), *divmod(at + b - a, 60), name))
        k = len(graph)
        graph.append('[%d:a]atrim=%.3f:%.3f,asetpts=PTS-STARTPTS,aresample=48000,'
                     'aformat=channel_layouts=stereo,volume=%.1fdB,adelay=%d:all=1[m%d]' %
                     (source, a, b, gain, round(at * 1000), k))
        labels += '[m%d]' % k
        at += b - a + pause
graph.append('%samix=inputs=%d:duration=first:normalize=0,alimiter=limit=0.9:level=0[a]' %
             (labels, len(graph) + 1))
subprocess.run(['ffmpeg', '-loglevel', 'error', '-y', '-i', film, *[x for c in carols for x in ('-i', c)],
                '-filter_complex', ';'.join(graph), '-map', '0:v', '-map', '[a]',
                '-map_metadata', '0', '-map_chapters', '0', '-c:v', 'copy',
                '-c:a', 'aac', '-b:a', '192k', '-movflags', '+faststart', target], check=True)
