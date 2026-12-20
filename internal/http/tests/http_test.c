#include "http/http.h"

#include <assert.h>
#include <stdlib.h>
#include <string.h>

int main(void)
{
    static const char first[] = "GET /health HTTP/1.1\r\nHost: localhost\r\n";
    static const char second[] = "Connection: close\r\n\r\n";
    static const char malformed[] = "GET / HTTP/1.x\r\n\r\n";
    http_Request request;

    http_Request_init(&request);
    assert(http_Request_execute(&request, first, sizeof(first) - 1u) ==
           HTTP_REQUEST_NEED_MORE);
    assert(http_Request_execute(&request, second, sizeof(second) - 1u) ==
           HTTP_REQUEST_COMPLETE);
    assert(strcmp(request.method, "GET") == 0);
    assert(strcmp(request.target, "/health") == 0);

    http_Request_init(&request);
    assert(http_Request_execute(&request, malformed, sizeof(malformed) - 1u) ==
           HTTP_REQUEST_INVALID);
    return EXIT_SUCCESS;
}
