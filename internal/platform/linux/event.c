#include "platform/event.h"

#include <errno.h>
#include <limits.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/epoll.h>
#include <unistd.h>

struct platform_EventLoop {
    int descriptor;
    struct epoll_event *events;
    size_t event_capacity;
};

static uint32_t platform_event_nativeFlags(unsigned int flags)
{
    uint32_t native_flags = EPOLLRDHUP;

    if (flags & PLATFORM_EVENT_READ) {
        native_flags |= EPOLLIN;
    }
    if (flags & PLATFORM_EVENT_WRITE) {
        native_flags |= EPOLLOUT;
    }
    return native_flags;
}

int platform_EventLoop_create(platform_EventLoop **loop)
{
    platform_EventLoop *candidate;

    if (loop == NULL) {
        errno = EINVAL;
        return -1;
    }
    candidate = calloc(1u, sizeof(*candidate));
    if (candidate == NULL) {
        return -1;
    }
    candidate->descriptor = epoll_create1(EPOLL_CLOEXEC);
    if (candidate->descriptor < 0) {
        free(candidate);
        return -1;
    }
    *loop = candidate;
    return 0;
}

void platform_EventLoop_destroy(platform_EventLoop *loop)
{
    if (loop == NULL) {
        return;
    }
    if (loop->descriptor >= 0) {
        (void)close(loop->descriptor);
    }
    free(loop->events);
    free(loop);
}

static int platform_event_control(platform_EventLoop *loop, int operation,
                                  int descriptor, unsigned int flags, void *data)
{
    struct epoll_event event;

    if (loop == NULL || descriptor < 0) {
        errno = EINVAL;
        return -1;
    }
    event.events = platform_event_nativeFlags(flags);
    event.data.ptr = data;
    return epoll_ctl(loop->descriptor, operation, descriptor, &event);
}

int platform_EventLoop_add(platform_EventLoop *loop, int descriptor,
                           unsigned int flags, void *data)
{
    return platform_event_control(loop, EPOLL_CTL_ADD, descriptor, flags, data);
}

int platform_EventLoop_modify(platform_EventLoop *loop, int descriptor,
                              unsigned int flags, void *data)
{
    return platform_event_control(loop, EPOLL_CTL_MOD, descriptor, flags, data);
}

int platform_EventLoop_remove(platform_EventLoop *loop, int descriptor)
{
    if (loop == NULL || descriptor < 0) {
        errno = EINVAL;
        return -1;
    }
    return epoll_ctl(loop->descriptor, EPOLL_CTL_DEL, descriptor, NULL);
}

int platform_EventLoop_wait(platform_EventLoop *loop, platform_Event *events,
                            size_t capacity, int timeout_milliseconds)
{
    struct epoll_event *native_events;
    int count;
    size_t i;

    if (loop == NULL || events == NULL || capacity == 0u || capacity > (size_t)INT_MAX) {
        errno = EINVAL;
        return -1;
    }
    if (capacity > loop->event_capacity) {
        native_events = realloc(loop->events, capacity * sizeof(*native_events));
        if (native_events == NULL) {
            return -1;
        }
        loop->events = native_events;
        loop->event_capacity = capacity;
    }
    count = epoll_wait(loop->descriptor, loop->events, (int)capacity, timeout_milliseconds);
    if (count < 0) {
        return -1;
    }
    for (i = 0u; i < (size_t)count; i++) {
        unsigned int flags = 0u;

        if (loop->events[i].events & (EPOLLIN | EPOLLPRI)) {
            flags |= PLATFORM_EVENT_READ;
        }
        if (loop->events[i].events & EPOLLOUT) {
            flags |= PLATFORM_EVENT_WRITE;
        }
        if (loop->events[i].events & EPOLLERR) {
            flags |= PLATFORM_EVENT_ERROR;
        }
        if (loop->events[i].events & (EPOLLHUP | EPOLLRDHUP)) {
            flags |= PLATFORM_EVENT_CLOSED;
        }
        events[i].flags = flags;
        events[i].data = loop->events[i].data.ptr;
    }
    return count;
}
