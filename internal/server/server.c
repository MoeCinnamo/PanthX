#include "server/server.h"

#include <errno.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <unistd.h>

#include "platform/event.h"
#include "runtime/coroutine.h"
#include "server/server_internal.h"

#define SERVER_EVENT_WAIT_MILLISECONDS 500

void server_server_logErrno(const char *message)
{
    int saved_errno = errno;

    (void)fprintf(stderr, "[ERROR] %s: %s\n", message, strerror(saved_errno));
    errno = saved_errno;
}

static void server_stateDestroy(server_State *server)
{
    size_t i;

    if (server->connections != NULL) {
        for (i = 0u; i < server->config->max_connections; i++) {
            server_connection_close(server, server->connections[i]);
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
        server_server_logErrno("Cannot initialize server runtime");
        goto cleanup;
    }
    server.connections = calloc(cfg->max_connections, sizeof(*server.connections));
    server.ready_events = calloc(server.event_capacity, sizeof(*server.ready_events));
    if (server.connections == NULL || server.ready_events == NULL) {
        server_server_logErrno("Cannot allocate server connection tables");
        goto cleanup;
    }
    server.listener = server_listener_create(cfg);
    if (server.listener < 0) {
        server_server_logErrno("Cannot create listener");
        goto cleanup;
    }
    if (platform_EventLoop_add(server.events, server.listener,
                               PLATFORM_EVENT_READ, NULL) < 0) {
        server_server_logErrno("Cannot register listener");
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
            server_server_logErrno("Event wait failed");
            goto cleanup;
        }
        for (i = 0; i < count; i++) {
            server_Connection *connection = server.ready_events[i].data;

            if (connection == NULL) {
                server_listener_acceptConnections(&server);
                continue;
            }
            if (server.ready_events[i].flags & PLATFORM_EVENT_ERROR) {
                server_connection_close(&server, connection);
                continue;
            }
            if (runtime_Coroutine_resume(connection->coroutine) < 0 ||
                runtime_Coroutine_isDone(connection->coroutine)) {
                server_connection_close(&server, connection);
            }
        }
    }
    result = 0;

cleanup:
    server_stateDestroy(&server);
    return result;
}
