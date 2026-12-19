#include <stdlib.h>

#ifdef PANTHX_HELP_ENABLED
#include <stdio.h>

#include "help/help.h"
#endif

int main(int argc, char *argv[])
{
#ifdef PANTHX_HELP_ENABLED
    if (!help_Usage_isRequest(argc, argv)) {
        if (fputs("[ERROR] Invalid arguments. Try panthx --help.\n", stderr) == EOF) {
            return EXIT_FAILURE;
        }
        return EXIT_FAILURE;
    }
    return help_Usage_printUsage(stdout) == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
#else
    (void)argc;
    (void)argv;
    return EXIT_FAILURE;
#endif
}
