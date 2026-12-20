#ifndef PANTHX_PLATFORM_SOCKET_H
#define PANTHX_PLATFORM_SOCKET_H

#include <stddef.h>
#include <sys/types.h>

// Configure a socket so a closed peer does not terminate the process on send.
// Return 0 on success or -1 with errno set.
int platform_Socket_setNoSignal(int descriptor);

// Send bytes without raising SIGPIPE. Return the byte count or -1 with errno set.
ssize_t platform_Socket_sendNoSignal(int descriptor, const void *buffer, size_t length);

#endif
