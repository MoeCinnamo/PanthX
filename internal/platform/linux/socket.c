#include "platform/socket.h"

#include <errno.h>
#include <sys/socket.h>

int platform_Socket_setNoSignal(int descriptor)
{
    if (descriptor < 0) {
        errno = EINVAL;
        return -1;
    }
    return 0;
}

ssize_t platform_Socket_sendNoSignal(int descriptor, const void *buffer, size_t length)
{
    return send(descriptor, buffer, length, MSG_NOSIGNAL);
}
