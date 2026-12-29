# Advent of Code 2026

This repository contains my solutions for Advent of Code 2026 in 8-bit Pascal, runnable on a ZX Spectrum Next. To build them you need my [PASTA/80](https://github.com/pleumann/pasta) cross-compiler that is modeled after the classic Turbo Pascal 3.0.

## Building and running

The ```build.sh``` script will do all the work for you. It generates a file `aoc26.zip` that you can copy to your Next and unpack in a folder of your choice (for instance, ```c:/aoc26```). Each day has a separate `.run` directory that you can simply select in the browser.

I did not put my input files into the repository because Eric Wastl, the creator of Advent of Code, does not like that. So you need to use your inputs. They have to be copied to the folder where you unpacked the `.zip` file and be called `day01.txt`, `day02.txt` and so on.

You need to run `setup.bas` once before running day 7. It installs a necessary file on the Pi Zero's SD card.

In addition to the solutions, there are two programs `movie.run` and `carols.run` that generate the into, the daily titles, the credits and the AY music. The output of all these programs was cut to the single movie file that you can find on [YouTube](https://youtu.be/uALQQ1176uk).

## Who wrote this?

With the exceptions mentioned in the credits, the puzzle solutions are my own. I did come up with the data structures and algorithms, but I did not necessarily type them all myself.

I relied on Claude Code Opus 5.5 (later 5.6) to write parts of the code, examine the input files, or simply run some quick experiments. Claude did, in particular, write most of the visualizations, often following my directions ("Can we show this value here and have an arrow pointing there?"), but sometimes also suggesting his ideas. He did contribute the music practically on his own, except inporporating my wishes. So, he organized free ABC notation files or notes from Wikipedia and converted them to AY music. Claude also cut the final video without me ever opening a video editing program.

Overall, it was a super-nice experience. It does feel a bit less of an achievement on the AoC side, even though I consider most of the actual puzzle solutions still mine. But all the rest was just so much fun to do. We tossed ideas around, tried stuff, sometimes we even giggled. It was like pair-programming this with a (very clever, admittedly) buddy. And I think the result is quite cool.
