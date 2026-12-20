#include "help/help.h"

#include <assert.h>
#include <stdlib.h>

int main(void)
{
    char *args[] = {"panthx", NULL, NULL, NULL};
    assert(!help_Usage_isRequest(1, args));

    args[1] = "help";
    assert(help_Usage_isRequest(2, args));
    args[1] = "-h";
    assert(help_Usage_isRequest(2, args));
    args[1] = "--help";
    assert(help_Usage_isRequest(2, args));

    args[2] = "extra";
    assert(!help_Usage_isRequest(3, args));
    args[2] = NULL;
    args[1] = "";
    assert(!help_Usage_isRequest(2, args));
    args[1] = "Help";
    assert(!help_Usage_isRequest(2, args));
    args[1] = "--helpful";
    assert(!help_Usage_isRequest(2, args));
    return EXIT_SUCCESS;
}
