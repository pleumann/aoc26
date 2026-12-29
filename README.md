# Advent of Code 2026

This repository contains my solutions for Advent of Code 2026 in 8-bit Pascal, runnable on a ZX Spectrum Next. To build them you need my [PASTA/80](https://github.com/pleumann/pasta80) cross-compiler that is modeled after the classic Turbo Pascal 3.0.

| ![Day 1](images/day01.png) | ![Day 2](images/day02.png) | ![Day 3](images/day03.png) |
|:---:|:---:|:---:|
| [Day 1: Dusty Shed](day01.pas) | [Day 2: Fulminating Farmland](day02.pas) | [Day 3: Foggy Forest](day03.pas) |
| ![Day 4](images/day04.png) | ![Day 5](images/day05.png) | ![Day 6](images/day06.png) |
| [Day 4: Perilous Pier](day04.pas) | [Day 5: Rhythmic Factory](day05.pas) | [Day 6: Obscured Airfield](day06.pas) |
| ![Day 7](images/day07.png) | ![Day 8](images/day08.png) | ![Day 9](images/day09.png) |
| [Day 7: Lava Flows](day07.pas) | [Day 8: Word Pass](day08.pas) | [Day 9: Peaceful Parlor](day09.pas) |
| ![Day 10](images/day10.png) | ![Day 11](images/day11.png) | ![Day 12](images/day12.png) |
| Day 10: Icy Expanse ([part 1](day10p1.pas), [part 2](day10p2.pas)) | [Day 11: Sprawling Warehouse](day11.pas) | [Day 12: Unfathomable Workshop](day12.pas) |

## Building and running

The ```build.sh``` script will do all the work for you. It generates a file `aoc26.zip` that you can copy to your Next and unpack wherever you like. It creates a folder named `aoc26`. Each day has a separate `.run` directory in there that you can simply select in the browser. The only exception is day 10, which has two of them: `day10p1.run` for part 1 and `day10p2.run` for part 2. The latter takes about 10 minutes.

Besides `pasta80`, the script needs `python3` and `zip`.

I did not put my input files into the repository because Eric Wastl, the creator of Advent of Code, does not like that. So you need to use your inputs. Put them into the `inputs` folder before running `build.sh`, then they become part of the `.zip` file. They have to be called `day01.txt`, `day02.txt` and so on. Without `build.sh`, copy each one into the `.run` directory of its day (`day10.txt` into both). I only tested the programs with my own inputs. Others might exceed some array sizes or the available memory.

You need to run `setup.run` once before running day 7, and again after each power cycle. It installs a necessary file on the Pi Zero "accelerator".

In addition to the solutions, there are two programs `movie.run` and `carols.run` that generate the intro, the daily titles, the credits and the AY music. The output of all these programs was cut to the single movie file that you can find on [YouTube](https://youtu.be/uALQQ1176uk).

## Who wrote this?

With the exceptions mentioned in the [credits](credits.txt), the puzzle solutions are my own. I did come up with the data structures and algorithms, but I did not necessarily type them all myself.

I relied on Claude Code Opus 5.5 (later 5.6) to write parts of the code, examine the input files, or simply run some quick experiments. Claude did, in particular, write most of the visualizations, often following my directions ("Can we show this value here and have an arrow pointing there?"), but sometimes also suggesting his ideas. He did contribute the music practically on his own, except incorporating my wishes. So, he organized free ABC notation files or notes from Wikipedia and converted them to AY music. Claude also cut the final video without me ever opening a video editing program.

Overall, it was a super-nice experience. It does feel a bit less of an achievement on the AoC side compared to [2022](https://github.com/pleumann/aoc22), even though I consider most of the actual puzzle solutions still mine. But all the rest was just so much fun to do. We tossed ideas around, tried stuff, sometimes we even giggled. It was like pair-programming this with a (very clever, admittedly) buddy. And I think the end result is quite cool.
