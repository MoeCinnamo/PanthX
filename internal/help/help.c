#include "help.h"

#include <stdbool.h>
#include <stdio.h>
#include <string.h>

bool help_Usage_isRequest(int argc, char *const argv[])
{
    return argc == 2 && (strcmp(argv[1], "help") == 0 ||
                         strcmp(argv[1], "-h") == 0 ||
                         strcmp(argv[1], "--help") == 0);
}

int help_Usage_printUsage(FILE *output)
{
    static const char usage[] =
        "PanthX - High-performance web server\n"
        "\n"
        "Usage:\n"
        "  panthx [options]\n"
        "\n"
        "Commands:\n"
        "  help          Show available commands and options\n"
        "\n"
        "Options:\n"
        "  -c, --config  Load a JSON configuration file\n"
        "  -h, --help    Show this help message\n";

    if (fputs(usage, output) == EOF || fflush(output) == EOF) {
        return -1;
    }
    return 0;
}
