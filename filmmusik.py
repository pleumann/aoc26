#!/usr/bin/env python3
"""Puts the Christmas carols under the finished movie.

Usage: python3 filmmusik.py <movie.mp4> <songs> [<songs> ...] <new movie.mp4>
(needs ffmpeg)

<songs> is a recording of carols.pas or carols.m4a from music.py. It can also be
split into several files, as long as all songs are in the usual order. The songs
are found by the pauses, the days in the movie by the chapters. The picture is
copied unchanged.
"""
import math, re, subprocess, sys
from music import ORDER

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
    (13, 13, ['punk']),
]
LEVEL = -21         # average volume of the songs in dB
STORM = -30         # and that of the storm
PUNK = -18.5        # this makes the calm beginning as loud as the other songs

film, *carols, target = sys.argv[1:]

def report(*args):
    p = subprocess.run(['ffmpeg', '-hide_banner', '-nostats', *args, '-f', 'null', '-'],
                       capture_output=True, text=True, check=True)
    return p.stderr

def find(source):
    """List of (begin, end): pauses from 1 second, below 30 seconds it is no song"""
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
    return songs

def mean(source, a, b):
    log = report('-ss', str(a), '-t', str(b - a), '-i', source, '-vn', '-af', 'volumedetect')
    return float(re.search(r'mean_volume: (-?[\d.]+)', log)[1])

songs = {}          # song -> (number of the recording, gain, begin, end)
spans = [(k, source, *span) for k, source in enumerate(carols, 1) for span in find(source)]
if len(spans) != len(ORDER):
    sys.exit('%d songs found, %d expected: %s' % (len(spans), len(ORDER), spans))
spans = dict(zip(ORDER, spans))
means = {name: mean(*span[1:]) for name, span in spans.items()}
for name, (k, source, a, b) in spans.items():
    if name == 'sturm':
        gain = STORM - means[name]
    elif name == 'punk':
        gain = PUNK - means[name]
    else:           # the same for all songs of a recording
        same = [n for n in spans if spans[n][0] == k and n not in ('sturm', 'punk')]
        length = sum(spans[n][3] - spans[n][2] for n in same)
        power = sum((spans[n][3] - spans[n][2]) * 10 ** (means[n] / 10) for n in same)
        gain = LEVEL - 10 * math.log10(power / length)
    songs[name] = k, gain, a, b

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
