#ifndef PANTHX_SERVER_SERVER_H
#define PANTHX_SERVER_SERVER_H

#include "config/config.h"

typedef int (*server_StopRequested)(void *context);

// Serve requests until should_stop returns non-zero. cfg and stop_context remain
// caller-owned; should_stop is called on the event-loop thread.
// Return 0 after a clean shutdown or -1 with errno set on failure.
int server_Server_run(const config_Config *cfg, server_StopRequested should_stop,
                      void *stop_context);

#endif
