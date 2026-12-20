#include "server/server.h"

#include <errno.h>
#include <fcntl.h>
#include <netdb.h>
#include <netinet/in.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <unistd.h>

#include "http/http.h"
#include "platform/event.h"
#include "platform/socket.h"
#include "runtime/coroutine.h"

#define SERVER_READ_BUFFER_SIZE 4096u
#define SERVER_RESPONSE_BUFFER_SIZE 512u
#define SERVER_EVENT_WAIT_MILLISECONDS 500

typedef struct server_State server_State;

typedef struct {
    server_State *server;
    int descriptor;
    size_t slot;
    runtime_Coroutine *coroutine;
    http_Request request;
    char read_buffer[SERVER_READ_BUFFER_SIZE];
    char response[SERVER_RESPONSE_BUFFER_SIZE];
    size_t response_size;
    size_t response_offset;
} server_Connection;

struct server_State {
    const config_Config *config;
    int listener;
    platform_EventLoop *events;
    runtime_CoroutineScheduler *coroutine_scheduler;
    server_Connection **connections;
    platform_Event *ready_events;
    size_t event_capacity;
    size_t next_slot;
    size_t active_connections;
};

static void server_logErrno(const char *message)
{
    int saved_errno = errno;

    (void)fprintf(stderr, "[ERROR] %s: %s\n", message, strerror(saved_errno));
    errno = saved_errno;
}

static int server_setDescriptorFlags(int descriptor)
{
    int status_flags = fcntl(descriptor, F_GETFL);
    int descriptor_flags;

    if (status_flags < 0 ||
        fcntl(descriptor, F_SETFL, status_flags | O_NONBLOCK) < 0) {
        return -1;
    }
    descriptor_flags = fcntl(descriptor, F_GETFD);
    if (descriptor_flags < 0 ||
        fcntl(descriptor, F_SETFD, descriptor_flags | FD_CLOEXEC) < 0) {
        return -1;
    }
    return 0;
}

static int server_createListener(const config_Config *config)
{
    struct addrinfo hints;
    struct addrinfo *addresses = NULL;
    struct addrinfo *address;
    char service[6];
    int result;
    int last_errno = EADDRNOTAVAIL;
    int listener = -1;

    (void)snprintf(service, sizeof(service), "%u", (unsigned int)config->listen_port);
    memset(&hints, 0, sizeof(hints));
    hints.ai_family = AF_UNSPEC;
    hints.ai_socktype = SOCK_STREAM;
    hints.ai_protocol = IPPROTO_TCP;
    result = getaddrinfo(config->listen_address, service, &hints, &addresses);
    if (result != 0) {
        (void)fprintf(stderr, "[ERROR] Cannot resolve listener address: %s\n",
                       gai_strerror(result));
        errno = EADDRNOTAVAIL;
        return -1;
    }

    for (address = addresses; address != NULL; address = address->ai_next) {
        int reuse_address = 1;

        listener = socket(address->ai_family, address->ai_socktype, address->ai_protocol);
        if (listener < 0) {
            last_errno = errno;
            continue;
        }
        if (setsockopt(listener, SOL_SOCKET, SO_REUSEADDR,
                       &reuse_address, sizeof(reuse_address)) < 0 ||
            server_setDescriptorFlags(listener) < 0 ||
            platform_Socket_setNoSignal(listener) < 0 ||
            bind(listener, address->ai_addr, address->ai_addrlen) < 0 ||
            listen(listener, 512) < 0) {
            last_errno = errno;
            (void)close(listener);
            listener = -1;
            continue;
        }
        break;
    }
    freeaddrinfo(addresses);
    if (listener < 0) {
        errno = last_errno;
    }
    return listener;
}

static int server_setResponse(server_Connection *connection, unsigned int status,
                              const char *reason, const char *body, int head_only,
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

static int server_prepareResponse(server_Connection *connection)
{
    const char *method = connection->request.method;
    const char *target = connection->request.target;
    int head_only = strcmp(method, "HEAD") == 0;

    if (strcmp(method, "GET") == 0 || head_only) {
        if (strcmp(target, "/") == 0) {
            return server_setResponse(connection, 200u, "OK", "PanthX\n", head_only, NULL);
        }
        if (strcmp(target, "/health") == 0) {
            return server_setResponse(connection, 200u, "OK", "ok\n", head_only, NULL);
        }
        return server_setResponse(connection, 404u, "Not Found", "Not Found\n",
                                  head_only, NULL);
    }
    return server_setResponse(connection, 405u, "Method Not Allowed",
                              "Method Not Allowed\n", 0, "GET, HEAD");
}

static int server_waitConnection(server_Connection *connection, unsigned int flags)
{
    if (platform_EventLoop_modify(connection->server->events, connection->descriptor,
                                  flags, connection) < 0) {
        return -1;
    }
    return runtime_Coroutine_yield(connection->coroutine);
}

static int server_sendResponse(server_Connection *connection)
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
            if (server_waitConnection(connection, PLATFORM_EVENT_WRITE) < 0) {
                return -1;
            }
            continue;
        }
        return -1;
    }
    return 0;
}

static void server_connectionEntry(void *argument)
{
    server_Connection *connection = argument;

    for (;;) {
        ssize_t received = recv(connection->descriptor, connection->read_buffer,
                                sizeof(connection->read_buffer), 0);

        if (received > 0) {
            http_RequestResult result = http_Request_execute(
                &connection->request, connection->read_buffer, (size_t)received);
            if (result == HTTP_REQUEST_INVALID) {
                if (server_setResponse(connection, 400u, "Bad Request",
                                       "Bad Request\n", 0, NULL) == 0) {
                    (void)server_sendResponse(connection);
                }
                return;
            }
            if (result == HTTP_REQUEST_COMPLETE) {
                if (server_prepareResponse(connection) == 0) {
                    (void)server_sendResponse(connection);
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
            if (server_waitConnection(connection, PLATFORM_EVENT_READ) < 0) {
                return;
            }
            continue;
        }
        return;
    }
}

static void server_closeConnection(server_State *server, server_Connection *connection)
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

static size_t server_findFreeSlot(server_State *server)
{
    size_t offset;

    for (offset = 0u; offset < server->config->max_connections; offset++) {
        size_t slot = (server->next_slot + offset) % server->config->max_connections;

        if (server->connections[slot] == NULL) {
            server->next_slot = (slot + 1u) % server->config->max_connections;
            return slot;
        }
    }
    return server->config->max_connections;
}

static void server_acceptConnections(server_State *server)
{
    for (;;) {
        int descriptor = accept(server->listener, NULL, NULL);
        server_Connection *connection;
        size_t slot;

        if (descriptor < 0) {
            if (errno == EINTR) {
                continue;
            }
            if (errno != EAGAIN && errno != EWOULDBLOCK) {
                server_logErrno("Accept failed");
            }
            return;
        }
        if (server_setDescriptorFlags(descriptor) < 0 ||
            platform_Socket_setNoSignal(descriptor) < 0) {
            (void)close(descriptor);
            continue;
        }
        if (server->active_connections >= server->config->max_connections) {
            (void)close(descriptor);
            continue;
        }
        slot = server_findFreeSlot(server);
        if (slot == server->config->max_connections) {
            (void)close(descriptor);
            continue;
        }
        connection = calloc(1u, sizeof(*connection));
        if (connection == NULL) {
            (void)close(descriptor);
            continue;
        }
        connection->server = server;
        connection->descriptor = descriptor;
        connection->slot = slot;
        http_Request_init(&connection->request);
        if (runtime_Coroutine_create(server->coroutine_scheduler,
                                     server_connectionEntry, connection,
                                     &connection->coroutine) < 0) {
            (void)close(descriptor);
            free(connection);
            continue;
        }
        if (platform_EventLoop_add(server->events, descriptor,
                                   PLATFORM_EVENT_READ, connection) < 0) {
            runtime_Coroutine_destroy(connection->coroutine);
            (void)close(descriptor);
            free(connection);
            continue;
        }
        server->connections[slot] = connection;
        server->active_connections++;
    }
}

static void server_stateDestroy(server_State *server)
{
    size_t i;

    if (server->connections != NULL) {
        for (i = 0u; i < server->config->max_connections; i++) {
            server_closeConnection(server, server->connections[i]);
        }
    }
    if (server->listener >= 0) {
        (void)close(server->listener);
    }
    platform_EventLoop_destroy(server->events);
    runtime_CoroutineScheduler_destroy(server->coroutine_scheduler);
    free(server->ready_events);
    free(server->connections);
}

int server_Server_run(const config_Config *cfg, server_StopRequested should_stop,
                      void *stop_context)
{
    server_State server;
    int result = -1;

    if (cfg == NULL || should_stop == NULL || cfg->listen_port == 0u ||
        cfg->max_connections == 0u) {
        errno = EINVAL;
        return -1;
    }
    memset(&server, 0, sizeof(server));
    server.config = cfg;
    server.listener = -1;
    server.event_capacity = cfg->max_connections + 1u;

    if (runtime_CoroutineScheduler_create(&server.coroutine_scheduler) < 0 ||
        platform_EventLoop_create(&server.events) < 0) {
        server_logErrno("Cannot initialize server runtime");
        goto cleanup;
    }
    server.connections = calloc(cfg->max_connections, sizeof(*server.connections));
    server.ready_events = calloc(server.event_capacity, sizeof(*server.ready_events));
    if (server.connections == NULL || server.ready_events == NULL) {
        server_logErrno("Cannot allocate server connection tables");
        goto cleanup;
    }
    server.listener = server_createListener(cfg);
    if (server.listener < 0) {
        server_logErrno("Cannot create listener");
        goto cleanup;
    }
    if (platform_EventLoop_add(server.events, server.listener,
                               PLATFORM_EVENT_READ, NULL) < 0) {
        server_logErrno("Cannot register listener");
        goto cleanup;
    }
    (void)fprintf(stderr, "[INFO] Listening on %s:%u with a %zu-connection limit.\n",
                   cfg->listen_address, (unsigned int)cfg->listen_port,
                   cfg->max_connections);

    while (!should_stop(stop_context)) {
        int count = platform_EventLoop_wait(
            server.events, server.ready_events, server.event_capacity,
            SERVER_EVENT_WAIT_MILLISECONDS);
        int i;

        if (count < 0) {
            if (errno == EINTR) {
                continue;
            }
            server_logErrno("Event wait failed");
            goto cleanup;
        }
        for (i = 0; i < count; i++) {
            server_Connection *connection = server.ready_events[i].data;

            if (connection == NULL) {
                server_acceptConnections(&server);
                continue;
            }
            if (server.ready_events[i].flags & PLATFORM_EVENT_ERROR) {
                server_closeConnection(&server, connection);
                continue;
            }
            if (runtime_Coroutine_resume(connection->coroutine) < 0 ||
                runtime_Coroutine_isDone(connection->coroutine)) {
                server_closeConnection(&server, connection);
            }
        }
    }
    result = 0;

cleanup:
    server_stateDestroy(&server);
    return result;
}
