#!/usr/bin/env python3
"""Solves the linear system written by day07.pas (day07.sys).

Runs on the Next's Pi; needs only the Python 3 standard library.

Input format (all integers, separated by blanks/newlines):
    NumIds NumEquations TargetId
    then per equation:  K  Col1 Coef1 .. ColK CoefK  Bx By

X and Y share the coefficients; both right-hand sides are carried along.
Exact arithmetic with fractions, sparse Gauss-Jordan elimination.

Writes one line "x,y" (or "not determined" / "contradiction") to the
output file and prints it.

Usage: python3 gauss.py [day07.sys [day07.res]]
"""

import sys
from fractions import Fraction


def read_system(path):
    with open(path) as f:
        nums = iter(int(t) for t in f.read().split())
    num_ids, num_eqs, target = next(nums), next(nums), next(nums)
    rows = []
    for _ in range(num_eqs):
        k = next(nums)
        row = {}
        for _ in range(k):
            col, coef = next(nums), next(nums)
            row[col] = row.get(col, 0) + coef
        bx, by = next(nums), next(nums)
        rows.append(({c: Fraction(v) for c, v in row.items() if v},
                     Fraction(bx), Fraction(by)))
    return num_ids, target, rows


def subtract(row, pivot, factor):
    """row -= factor * pivot (coefficients only)."""
    for c, v in pivot.items():
        nv = row.get(c, 0) - factor * v
        if nv:
            row[c] = nv
        else:
            row.pop(c, None)


def solve(rows):
    """Returns {col: (coeffs, bx, by)} in reduced row echelon form,
    or None if the system is contradictory."""
    piv = {}
    for row, bx, by in rows:
        row = dict(row)
        # Reduce by existing pivot rows
        while True:
            c = next((c for c in row if c in piv), None)
            if c is None:
                break
            f = row[c]
            prow, pbx, pby = piv[c]
            subtract(row, prow, f)
            bx -= f * pbx
            by -= f * pby
        if not row:
            if bx or by:
                return None
            continue
        # Normalise on the smallest column
        c = min(row)
        f = row[c]
        row = {k: v / f for k, v in row.items()}
        bx /= f
        by /= f
        # Eliminate c from earlier pivot rows
        for pc, (prow, pbx, pby) in piv.items():
            g = prow.get(c)
            if g:
                subtract(prow, row, g)
                piv[pc] = (prow, pbx - g * bx, pby - g * by)
        piv[c] = (row, bx, by)
    return piv


def fmt(v):
    return str(v.numerator) if v.denominator == 1 else str(float(v))


def main():
    src = sys.argv[1] if len(sys.argv) > 1 else "day07.sys"
    dst = sys.argv[2] if len(sys.argv) > 2 else "day07.res"

    _, target, rows = read_system(src)
    piv = solve(rows)

    if piv is None:
        result = "contradiction"
    elif target < 0 or target not in piv or len(piv[target][0]) != 1:
        result = "not determined"
    else:
        _, bx, by = piv[target]
        result = fmt(bx) + "," + fmt(by)

    with open(dst, "w") as f:
        f.write(result + "\r\n")
    print(result)


if __name__ == "__main__":
    main()
