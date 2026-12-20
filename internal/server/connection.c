#include "server/server_internal.h"

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#include "http/http.h"
#include "platform/event.h"
#include "platform/socket.h"
#include "runtime/coroutine.h"

static int server_connection_setResponse(server_Connection *connection,
                                         unsigned int status, const char *reason,
                                         const char *body, int head_only,
                                         const char *allow)
{
    size_t body_size = strlen(body);
    int header_size;

    if (allow != NULL) {
        header_size = snprintf(connection->response, sizeof(connection->response),
                               "HTTP/1.1 %u %s\r\n"
                               "Server: PanthX\r\n"
                               "Content-Type: text/plain; charset=utf-8\r\n"
                               "Content-Length: %zu\r\n"
                               "Allow: %s\r\n"
                               "Connection: close\r\n\r\n",
                               status, reason, body_size, allow);
    } else {
        header_size = snprintf(connection->response, sizeof(connection->response),
                               "HTTP/1.1 %u %s\r\n"
                               "Server: PanthX\r\n"
                               "Content-Type: text/plain; charset=utf-8\r\n"
                               "Content-Length: %zu\r\n"
                               "Connection: close\r\n\r\n",
                               status, reason, body_size);
    }
    if (header_size < 0 || (size_t)header_size >= sizeof(connection->response) ||
        body_size > sizeof(connection->response) - (size_t)header_size) {
        errno = EOVERFLOW;
        return -1;
    }
    if (!head_only) {
        memcpy(connection->response + header_size, body, body_size);
    }
    connection->response_size = (size_t)header_size + (head_only ? 0u : body_size);
    connection->response_offset = 0u;
    return 0;
}

static int server_connection_prepareResponse(server_Connection *connection)
{
    const char *method = connection->request.method;
    const char *target = connection->request.target;
    int head_only = strcmp(method, "HEAD") == 0;

    if (strcmp(method, "GET") == 0 || head_only) {
        if (strcmp(target, "/") == 0) {
            return server_connection_setResponse(
                connection, 200u, "OK", "PanthX\n", head_only, NULL);
        }
        if (strcmp(target, "/health") == 0) {
            return server_connection_setResponse(
                connection, 200u, "OK", "ok\n", head_only, NULL);
        }
        return server_connection_setResponse(
            connection, 404u, "Not Found", "Not Found\n", head_only, NULL);
    }
    return server_connection_setResponse(
        connection, 405u, "Method Not Allowed", "Method Not Allowed\n", 0,
        "GET, HEAD");
}

static int server_connection_wait(server_Connection *connection,
                                  unsigned int flags)
{
    if (platform_EventLoop_modify(connection->server->events,
                                  connection->descriptor, flags,
                                  connection) < 0) {
        return -1;
    }
    return runtime_Coroutine_yield(connection->coroutine);
}

static int server_connection_sendResponse(server_Connection *connection)
{
    while (connection->response_offset < connection->response_size) {
        ssize_t sent = platform_Socket_sendNoSignal(
            connection->descriptor,
            connection->response + connection->response_offset,
            connection->response_size - connection->response_offset);

        if (sent > 0) {
            connection->response_offset += (size_t)sent;
            continue;
        }
        if (sent == 0) {
            errno = EPIPE;
            return -1;
        }
        if (errno == EINTR) {
            continue;
        }
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            if (server_connection_wait(connection, PLATFORM_EVENT_WRITE) < 0) {
                return -1;
            }
            continue;
        }
        return -1;
    }
    return 0;
}

void server_connection_entry(void *argument)
{
    server_Connection *connection = argument;

    for (;;) {
        ssize_t received = recv(connection->descriptor, connection->read_buffer,
                                sizeof(connection->read_buffer), 0);

        if (received > 0) {
            http_RequestResult result = http_Request_execute(
                &connection->request, connection->read_buffer, (size_t)received);
            if (result == HTTP_REQUEST_INVALID) {
                if (server_connection_setResponse(
                        connection, 400u, "Bad Request", "Bad Request\n", 0,
                        NULL) == 0) {
                    (void)server_connection_sendResponse(connection);
                }
                return;
            }
            if (result == HTTP_REQUEST_COMPLETE) {
                if (server_connection_prepareResponse(connection) == 0) {
                    (void)server_connection_sendResponse(connection);
                }
                return;
            }
            continue;
        }
        if (received == 0) {
            return;
        }
        if (errno == EINTR) {
            continue;
        }
        if (errno == EAGAIN || errno == EWOULDBLOCK) {
            if (server_connection_wait(connection, PLATFORM_EVENT_READ) < 0) {
                return;
            }
            continue;
        }
        return;
    }
}

void server_connection_close(server_State *server, server_Connection *connection)
{
    if (connection == NULL) {
        return;
    }
    (void)platform_EventLoop_remove(server->events, connection->descriptor);
    if (connection->descriptor >= 0) {
        (void)close(connection->descriptor);
    }
    runtime_Coroutine_destroy(connection->coroutine);
    server->connections[connection->slot] = NULL;
    if (server->active_connections > 0u) {
        server->active_connections--;
    }
    free(connection);
}
