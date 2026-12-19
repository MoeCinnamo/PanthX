#include <stdlib.h>

#ifdef APP_HELP
#include <stdio.h>

#include "app/help.h"
#endif

int main(int argc, char *argv[])
{
#ifdef APP_HELP
    if (!app_Help_isRequest(argc, argv)) {
        if (fputs("[ERROR] Invalid arguments. Try panthx --help.\n", stderr) == EOF) {
            return EXIT_FAILURE;
        }
        return EXIT_FAILURE;
    }
    return app_Help_printUsage(stdout) == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
#else
    (void)argc;
    (void)argv;
    return EXIT_FAILURE;
#endif
}
