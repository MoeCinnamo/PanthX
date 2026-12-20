#ifndef PANTHX_SERVER_SERVER_INTERNAL_H
#define PANTHX_SERVER_SERVER_INTERNAL_H

#include <stddef.h>

#include "http/http.h"
#include "platform/event.h"
#include "runtime/coroutine.h"
#include "server/server.h"

#define SERVER_READ_BUFFER_SIZE 4096u
#define SERVER_RESPONSE_BUFFER_SIZE 512u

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

// Log message with the current errno while preserving errno for the caller.
void server_server_logErrno(const char *message);

// Create and configure a nonblocking listener for config.
// Return the listener descriptor or -1 with errno set on failure.
int server_listener_create(const config_Config *config);

// Accept all pending connections and schedule them in server.
// Rejected connections are closed; accept errors are logged.
void server_listener_acceptConnections(server_State *server);

// Run the request coroutine for a connection passed as argument.
// The connection remains owned by the server until server_connection_close.
void server_connection_entry(void *argument);

// Remove, destroy, and free a connection owned by server.
// A null connection is ignored.
void server_connection_close(server_State *server, server_Connection *connection);

#endif
