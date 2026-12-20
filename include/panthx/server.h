#ifndef PANTHX_INCLUDE_SERVER_H
#define PANTHX_INCLUDE_SERVER_H

#include <stddef.h>
#include <stdint.h>

#if defined(__GNUC__) || defined(__clang__)
#define PANTHX_API __attribute__((visibility("default")))
#else
#define PANTHX_API
#endif

#ifdef __cplusplus
extern "C" {
#endif

typedef int (*panthx_ServerStopRequested)(void *context);

typedef struct {
    const char *listen_address;
    uint16_t listen_port;
    size_t max_connections;
    panthx_ServerStopRequested should_stop;
    void *stop_context;
} panthx_ServerConfig;

// Run the Linux HTTP server until config->should_stop returns non-zero.
// config, listen_address, callback, and callback context remain caller-owned
// and must remain valid until this function returns. The callback runs on the
// server thread and must not block. Return 0 after clean shutdown or -1 with
// errno set for invalid configuration, initialization, or runtime failure.
PANTHX_API int panthx_Server_run(const panthx_ServerConfig *config);

#ifdef __cplusplus
}
#endif

#endif
