#include "http/http.h"

#include <string.h>

static int http_http_append(char *destination, size_t capacity, size_t *used,
                            const char *data, size_t length, llhttp_t *parser)
{
    http_Request *request = (http_Request *)parser->data;

    if (length >= capacity - *used) {
        request->invalid = 1;
        llhttp_set_error_reason(parser, "HTTP request field exceeds its limit");
        return HPE_USER;
    }
    memcpy(destination + *used, data, length);
    *used += length;
    destination[*used] = '\0';
    return 0;
}

static int http_http_onMethod(llhttp_t *parser, const char *data, size_t length)
{
    http_Request *request = (http_Request *)parser->data;

    return http_http_append(request->method, sizeof(request->method),
                            &request->method_length, data, length, parser);
}

static int http_http_onUrl(llhttp_t *parser, const char *data, size_t length)
{
    http_Request *request = (http_Request *)parser->data;

    return http_http_append(request->target, sizeof(request->target),
                            &request->target_length, data, length, parser);
}

static int http_http_onMessageComplete(llhttp_t *parser)
{
    http_Request *request = (http_Request *)parser->data;

    request->complete = 1;
    return HPE_PAUSED;
}

void http_Request_init(http_Request *request)
{
    if (request == NULL) {
        return;
    }
    memset(request, 0, sizeof(*request));
    llhttp_settings_init(&request->settings);
    request->settings.on_method = http_http_onMethod;
    request->settings.on_url = http_http_onUrl;
    request->settings.on_message_complete = http_http_onMessageComplete;
    llhttp_init(&request->parser, HTTP_REQUEST, &request->settings);
    request->parser.data = request;
}

http_RequestResult http_Request_execute(http_Request *request, const char *data, size_t length)
{
    llhttp_errno_t result;

    if (request == NULL || data == NULL || length == 0u || request->invalid) {
        return HTTP_REQUEST_INVALID;
    }
    if (request->complete) {
        return HTTP_REQUEST_COMPLETE;
    }
    if (length > HTTP_REQUEST_BYTES_LIMIT - request->wire_bytes) {
        request->invalid = 1;
        return HTTP_REQUEST_INVALID;
    }
    request->wire_bytes += length;
    result = llhttp_execute(&request->parser, data, length);
    if (result == HPE_PAUSED && request->complete) {
        return HTTP_REQUEST_COMPLETE;
    }
    if (result != HPE_OK) {
        request->invalid = 1;
        return HTTP_REQUEST_INVALID;
    }
    return request->complete ? HTTP_REQUEST_COMPLETE : HTTP_REQUEST_NEED_MORE;
}
