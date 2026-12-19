#ifndef PANTHX_HELP_H
#define PANTHX_HELP_H

#include <stdbool.h>
#include <stdio.h>

// Inspect argc and borrowed argv, including argv[0]. Accept no command or one help command.
// Return true for an accepted request and false otherwise; this function cannot fail.
bool help_Usage_isRequest(int argc, char *const argv[]);

// Write and flush English help to caller-owned output without taking ownership.
// Return 0 on success or -1 if writing or flushing fails.
int help_Usage_printUsage(FILE *output);

#endif
