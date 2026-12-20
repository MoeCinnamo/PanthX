#ifndef PANTHX_PLATFORM_EVENT_H
#define PANTHX_PLATFORM_EVENT_H

#include <stddef.h>

#define PLATFORM_EVENT_READ 0x01u
#define PLATFORM_EVENT_WRITE 0x02u
#define PLATFORM_EVENT_ERROR 0x04u
#define PLATFORM_EVENT_CLOSED 0x08u

typedef struct platform_EventLoop platform_EventLoop;

typedef struct {
    unsigned int flags;
    void *data;
} platform_Event;

// Create a platform event loop and transfer ownership through *loop.
// Return 0 on success or -1 with errno set.
int platform_EventLoop_create(platform_EventLoop **loop);

// Release a loop created by platform_EventLoop_create.
void platform_EventLoop_destroy(platform_EventLoop *loop);

// Register or update a descriptor and its caller-owned data pointer.
// Return 0 on success or -1 with errno set.
int platform_EventLoop_add(platform_EventLoop *loop, int descriptor,
                           unsigned int flags, void *data);
int platform_EventLoop_modify(platform_EventLoop *loop, int descriptor,
                              unsigned int flags, void *data);

// Remove a registered descriptor. Return 0 on success or -1 with errno set.
int platform_EventLoop_remove(platform_EventLoop *loop, int descriptor);

// Wait for events and return their count, or -1 with errno set.
int platform_EventLoop_wait(platform_EventLoop *loop, platform_Event *events,
                            size_t capacity, int timeout_milliseconds);

#endif
