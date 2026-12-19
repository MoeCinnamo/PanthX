#include "app/help.h"

#include <assert.h>
#include <stdlib.h>

int main(void)
{
    char *args[] = {"panthx", NULL, NULL, NULL};
    assert(app_Help_isRequest(1, args));

    args[1] = "help";
    assert(app_Help_isRequest(2, args));
    args[1] = "-h";
    assert(app_Help_isRequest(2, args));
    args[1] = "--help";
    assert(app_Help_isRequest(2, args));

    args[2] = "extra";
    assert(!app_Help_isRequest(3, args));
    args[2] = NULL;
    args[1] = "";
    assert(!app_Help_isRequest(2, args));
    args[1] = "Help";
    assert(!app_Help_isRequest(2, args));
    args[1] = "--helpful";
    assert(!app_Help_isRequest(2, args));
    return EXIT_SUCCESS;
}
