#include "runtime/coroutine.h"

#include <errno.h>
#include <stdint.h>
#include <stdlib.h>

#include <libucontext/libucontext.h>

#define RUNTIME_COROUTINE_STACK_SIZE (64u * 1024u)

struct runtime_CoroutineScheduler {
    libucontext_ucontext_t main;
};

struct runtime_Coroutine {
    runtime_CoroutineScheduler *scheduler;
    libucontext_ucontext_t context;
    runtime_CoroutineEntry entry;
    void *argument;
    void *stack;
    int finished;
};

static void runtime_coroutine_entry(uintptr_t raw_coroutine)
{
    runtime_Coroutine *coroutine = (runtime_Coroutine *)raw_coroutine;

    coroutine->entry(coroutine->argument);
    coroutine->finished = 1;
}

int runtime_CoroutineScheduler_create(runtime_CoroutineScheduler **scheduler)
{
    runtime_CoroutineScheduler *candidate;

    if (scheduler == NULL) {
        errno = EINVAL;
        return -1;
    }
    candidate = calloc(1u, sizeof(*candidate));
    if (candidate == NULL) {
        return -1;
    }
    *scheduler = candidate;
    return 0;
}

void runtime_CoroutineScheduler_destroy(runtime_CoroutineScheduler *scheduler)
{
    free(scheduler);
}

int runtime_Coroutine_create(runtime_CoroutineScheduler *scheduler,
                             runtime_CoroutineEntry entry, void *argument,
                             runtime_Coroutine **coroutine)
{
    runtime_Coroutine *candidate;

    if (scheduler == NULL || entry == NULL || coroutine == NULL) {
        errno = EINVAL;
        return -1;
    }
    candidate = calloc(1u, sizeof(*candidate));
    if (candidate == NULL) {
        return -1;
    }
    candidate->stack = malloc(RUNTIME_COROUTINE_STACK_SIZE);
    if (candidate->stack == NULL) {
        free(candidate);
        return -1;
    }
    candidate->scheduler = scheduler;
    candidate->entry = entry;
    candidate->argument = argument;
    if (libucontext_getcontext(&candidate->context) != 0) {
        int saved_errno = errno;
        free(candidate->stack);
        free(candidate);
        errno = saved_errno;
        return -1;
    }
    candidate->context.uc_stack.ss_sp = candidate->stack;
    candidate->context.uc_stack.ss_size = RUNTIME_COROUTINE_STACK_SIZE;
    candidate->context.uc_stack.ss_flags = 0;
    candidate->context.uc_link = &scheduler->main;
    libucontext_makecontext(&candidate->context,
                            (void (*)(void))runtime_coroutine_entry, 1,
                            (unsigned long)(uintptr_t)candidate);
    *coroutine = candidate;
    return 0;
}

int runtime_Coroutine_resume(runtime_Coroutine *coroutine)
{
    runtime_CoroutineScheduler *scheduler;

    if (coroutine == NULL || coroutine->finished) {
        errno = EINVAL;
        return -1;
    }
    scheduler = coroutine->scheduler;
    if (libucontext_swapcontext(&scheduler->main, &coroutine->context) != 0) {
        return -1;
    }
    return 0;
}

int runtime_Coroutine_yield(runtime_Coroutine *coroutine)
{
    runtime_CoroutineScheduler *scheduler;

    if (coroutine == NULL || coroutine->scheduler == NULL) {
        errno = EINVAL;
        return -1;
    }
    scheduler = coroutine->scheduler;
    if (libucontext_swapcontext(&coroutine->context, &scheduler->main) != 0) {
        return -1;
    }
    return 0;
}

int runtime_Coroutine_isDone(const runtime_Coroutine *coroutine)
{
    return coroutine == NULL || coroutine->finished;
}

void runtime_Coroutine_destroy(runtime_Coroutine *coroutine)
{
    if (coroutine == NULL) {
        return;
    }
    free(coroutine->stack);
    free(coroutine);
}
