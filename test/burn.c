/* Stand-in for an app process in test/run.zsh.
   No arguments: burn one CPU core. Any argument: sit idle. */
#include <unistd.h>

int main(int argc, char **argv) {
  (void)argv;
  if (argc > 1)
    for (;;) pause();
  volatile unsigned long x = 0;
  for (;;) x++;
}
