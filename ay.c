/* Turns AY register dumps into sound: three AY-3-8912 as in the ZX Spectrum
   Next, clocked at 1.7734 MHz, registers written 50 times per second.

   cc -O2 -o ay ay.c -lm
   ay <dump >raw     dump: 3 * 14 bytes per frame, raw: 48 kHz stereo s16le */
#include <math.h>
#include <stdio.h>

static const double level[16] = {0, .0100, .0145, .0211, .0307, .0455, .0645,
  .1074, .1266, .2050, .2922, .3728, .4925, .6353, .8056, 1};
/* A a little left, B in the middle, C a little right */
static const double left[3] = {.62, .5, .38};

int main(void) {
  unsigned char r[3][14];
  int count[3][3] = {{0}}, out[3][3] = {{0}}, ncount[3] = {0};
  unsigned rng[3] = {1, 1, 1};
  double left_over = 0, last[2] = {0}, lp[2] = {0}, dc[2] = {0};
  const double ticks = 1773400.0 / 8 / 48000;       /* AY steps per sample */

  while (fread(r, 1, sizeof r, stdin) == sizeof r)
    for (int s = 0; s < 960; s++) {
      /* exact average over the sample: a step can belong to two samples */
      double sum[2] = {last[0] * left_over, last[1] * left_over};
      double need = ticks - left_over;
      for (; need > 0; need -= 1) {
        double now[2] = {0};
        for (int k = 0; k < 3; k++) {
          int np = r[k][6] & 31;
          if (++ncount[k] >= 2 * (np ? np : 1)) {
            ncount[k] = 0;
            rng[k] = rng[k] >> 1 | ((rng[k] ^ rng[k] >> 3) & 1) << 16;
          }
          for (int c = 0; c < 3; c++) {
            int p = r[k][2 * c] | (r[k][2 * c + 1] & 15) << 8;
            if (++count[k][c] >= (p ? p : 1)) { count[k][c] = 0; out[k][c] ^= 1; }
            int on = (out[k][c] | (r[k][7] >> c & 1)) &
                     ((rng[k] & 1) | (r[k][7] >> (c + 3) & 1));
            double v = on ? level[r[k][8 + c] & 15] : 0;
            now[0] += v * left[c];
            now[1] += v * (1 - left[c]);
          }
        }
        double part = need < 1 ? need : 1;
        left_over = 1 - part;
        for (int i = 0; i < 2; i++) { sum[i] += now[i] * part; last[i] = now[i]; }
      }
      for (int i = 0; i < 2; i++) {
        double x = sum[i] / ticks;
        lp[i] += .55 * (x - lp[i]);                 /* soften the edges */
        dc[i] += .0015 * (lp[i] - dc[i]);           /* remove the DC part */
        double y = tanh((lp[i] - dc[i]) * .35) * 40000;
        short o = (short)y;
        fwrite(&o, 2, 1, stdout);
      }
    }
  return 0;
}
