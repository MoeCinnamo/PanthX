#ifndef PANTHX_HELP_H
#define PANTHX_HELP_H

#include <stdbool.h>
#include <stdio.h>

// Inspect borrowed argv for one help command or flag.
// Return true for help and false for all other argument lists; this function cannot fail.
bool help_Usage_isRequest(int argc, char *const argv[]);

// Write and flush English help to caller-owned output without taking ownership.
// Return 0 on success or -1 if writing or flushing fails.
int help_Usage_printUsage(FILE *output);

#endif
