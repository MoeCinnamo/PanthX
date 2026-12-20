#ifndef PANTHX_HTTP_HTTP_H
#define PANTHX_HTTP_HTTP_H

#include <stddef.h>

#include "llhttp.h"

#define HTTP_REQUEST_TARGET_CAPACITY 2048u
#define HTTP_REQUEST_METHOD_CAPACITY 16u
#define HTTP_REQUEST_BYTES_LIMIT 16384u

typedef struct {
    llhttp_t parser;
    llhttp_settings_t settings;
    char method[HTTP_REQUEST_METHOD_CAPACITY];
    char target[HTTP_REQUEST_TARGET_CAPACITY];
    size_t method_length;
    size_t target_length;
    size_t wire_bytes;
    int complete;
    int invalid;
} http_Request;

typedef enum {
    HTTP_REQUEST_INVALID = -1,
    HTTP_REQUEST_NEED_MORE = 0,
    HTTP_REQUEST_COMPLETE = 1
} http_RequestResult;

// Initialize a request parser. request must not be NULL.
void http_Request_init(http_Request *request);

// Feed bytes to the parser, preserving state across calls.
// Return NEED_MORE, COMPLETE, or INVALID; input remains caller-owned.
http_RequestResult http_Request_execute(http_Request *request, const char *data, size_t length);

#endif
