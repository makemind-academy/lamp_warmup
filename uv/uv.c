/*
 * uv.c — a C stand-in for the controller of a UV water steriliser.
 *
 * There is no hardware in this sample. This program plays the controller,
 * the UV lamp and the water valve. A UV lamp kills nothing until it has
 * warmed up, and nothing at all once it has failed; water that passes it
 * then goes on to the taps untreated, and it looks the same. A screen that
 * opens the valve and then finds out about the lamp is late. So the
 * controller itself lets water through only once the lamp is ready: it
 * refuses to open the valve while the lamp is off or warming up (it says
 * how long is left), and it closes the valve the moment the lamp fails, and
 * before the lamp is switched off. A failed lamp is not switched on again
 * until it has been replaced. "fail" and "replace" stand in for the lamp
 * burning out and being changed. The lamp warms up for 15 reports (4.5 s).
 * It reports every 0.3 s.
 *
 *   in:  lamp on | lamp off | open | close | fail | replace
 *   out: {"event":"lamp failed · valve closed at once · untreated water does not pass"}
 *        {"lamp":"warming","left":3,"valve":false}
 *
 * Build: cc -O2 -o uv uv.c
 */
#include <stdio.h>
#include <string.h>
#include <sys/select.h>

#define WARM_REPORTS 15

enum { OFF, WARMING, READY, FAILED };
static const char *name[] = { "off", "warming", "ready", "failed" };

int main(void) {
    setvbuf(stdout, NULL, _IOLBF, 0);
    /* Unbuffered: a second command already sent must stay visible to select(). */
    setvbuf(stdin, NULL, _IONBF, 0);
    int lamp = OFF, left = 0, valve = 0;
    char line[32];
    for (;;) {
        fd_set fds;
        FD_ZERO(&fds);
        FD_SET(0, &fds);
        struct timeval tv = { 0, 300000 };
        if (select(1, &fds, NULL, NULL, &tv) > 0) {
            if (!fgets(line, sizeof line, stdin)) return 0;
            if (strncmp(line, "lamp on", 7) == 0) {
                if (lamp == FAILED) {
                    printf("{\"event\":\"refused: the lamp has failed · replace it first\"}\n");
                } else if (lamp == OFF) {
                    lamp = WARMING;
                    left = WARM_REPORTS;
                    printf("{\"event\":\"lamp on · warming up for %.1f s\"}\n", WARM_REPORTS * 0.3);
                }
            } else if (strncmp(line, "lamp off", 8) == 0) {
                if (lamp == WARMING || lamp == READY) {
                    if (valve) {
                        valve = 0;
                        printf("{\"event\":\"valve closed first · then the lamp went off\"}\n");
                    } else {
                        printf("{\"event\":\"lamp off\"}\n");
                    }
                    lamp = OFF;
                }
            } else if (strncmp(line, "open", 4) == 0) {
                if (lamp == OFF) {
                    printf("{\"event\":\"refused: the lamp is off · untreated water does not pass\"}\n");
                } else if (lamp == FAILED) {
                    printf("{\"event\":\"refused: the lamp has failed · untreated water does not pass\"}\n");
                } else if (lamp == WARMING) {
                    printf("{\"event\":\"refused: the lamp is warming up · %.1f s to go\"}\n", left * 0.3);
                } else if (!valve) {
                    valve = 1;
                    printf("{\"event\":\"valve opened · the lamp is ready\"}\n");
                }
            } else if (strncmp(line, "close", 5) == 0) {
                if (valve) {
                    valve = 0;
                    printf("{\"event\":\"valve closed by the operator\"}\n");
                }
            } else if (strncmp(line, "fail", 4) == 0) {
                if (lamp == WARMING || lamp == READY) {
                    /* Closed when the lamp fails, not at the next report. */
                    if (valve) {
                        valve = 0;
                        printf("{\"event\":\"lamp failed · valve closed at once · untreated water does not pass\"}\n");
                    } else {
                        printf("{\"event\":\"lamp failed\"}\n");
                    }
                    lamp = FAILED;
                }
            } else if (strncmp(line, "replace", 7) == 0) {
                if (lamp == FAILED) {
                    lamp = OFF;
                    printf("{\"event\":\"lamp replaced · off until switched on\"}\n");
                }
            }
            continue;
        }
        if (lamp == WARMING && --left == 0) {
            lamp = READY;
            printf("{\"event\":\"lamp ready\"}\n");
        }
        printf("{\"lamp\":\"%s\",\"left\":%d,\"valve\":%s}\n", name[lamp], left, valve ? "true" : "false");
    }
}
