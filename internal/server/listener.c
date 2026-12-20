#include "server/server_internal.h"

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
#include "platform/socket.h"
#include "runtime/coroutine.h"

static int server_listener_setDescriptorFlags(int descriptor)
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

int server_listener_create(const config_Config *config)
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

        listener = socket(address->ai_family, address->ai_socktype,
                          address->ai_protocol);
        if (listener < 0) {
            last_errno = errno;
            continue;
        }
        if (setsockopt(listener, SOL_SOCKET, SO_REUSEADDR,
                       &reuse_address, sizeof(reuse_address)) < 0 ||
            server_listener_setDescriptorFlags(listener) < 0 ||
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

static size_t server_listener_findFreeSlot(server_State *server)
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

void server_listener_acceptConnections(server_State *server)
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
                server_server_logErrno("Accept failed");
            }
            return;
        }
        if (server_listener_setDescriptorFlags(descriptor) < 0 ||
            platform_Socket_setNoSignal(descriptor) < 0) {
            (void)close(descriptor);
            continue;
        }
        if (server->active_connections >= server->config->max_connections) {
            (void)close(descriptor);
            continue;
        }
        slot = server_listener_findFreeSlot(server);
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
                                     server_connection_entry, connection,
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
