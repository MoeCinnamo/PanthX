#include "runtime/coroutine.h"

#include <errno.h>
#include <stdlib.h>

#include "aco.h"

struct runtime_CoroutineScheduler {
    aco_t *main;
    aco_share_stack_t *shared_stack;
};

struct runtime_Coroutine {
    runtime_CoroutineScheduler *scheduler;
    aco_t *context;
    runtime_CoroutineEntry entry;
    void *argument;
};

static void runtime_coroutine_entry(void)
{
    runtime_Coroutine *coroutine = aco_get_arg();

    coroutine->entry(coroutine->argument);
    aco_exit();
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
    aco_thread_init(NULL);
    candidate->main = aco_create(NULL, NULL, 0u, NULL, NULL);
    candidate->shared_stack = aco_share_stack_new(0u);
    if (candidate->main == NULL || candidate->shared_stack == NULL) {
        if (candidate->shared_stack != NULL) {
            aco_share_stack_destroy(candidate->shared_stack);
        }
        if (candidate->main != NULL) {
            aco_destroy(candidate->main);
        }
        free(candidate);
        errno = ENOMEM;
        return -1;
    }
    *scheduler = candidate;
    return 0;
}

void runtime_CoroutineScheduler_destroy(runtime_CoroutineScheduler *scheduler)
{
    if (scheduler == NULL) {
        return;
    }
    aco_share_stack_destroy(scheduler->shared_stack);
    aco_destroy(scheduler->main);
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
    candidate->scheduler = scheduler;
    candidate->entry = entry;
    candidate->argument = argument;
    candidate->context = aco_create(scheduler->main, scheduler->shared_stack, 0u,
                                    runtime_coroutine_entry, candidate);
    if (candidate->context == NULL) {
        free(candidate);
        errno = ENOMEM;
        return -1;
    }
    *coroutine = candidate;
    return 0;
}

int runtime_Coroutine_resume(runtime_Coroutine *coroutine)
{
    if (coroutine == NULL || coroutine->context == NULL ||
        coroutine->context->is_end != 0) {
        errno = EINVAL;
        return -1;
    }
    aco_resume(coroutine->context);
    return 0;
}

int runtime_Coroutine_yield(runtime_Coroutine *coroutine)
{
    if (coroutine == NULL || coroutine->context == NULL) {
        errno = EINVAL;
        return -1;
    }
    aco_yield1(coroutine->context);
    return 0;
}

int runtime_Coroutine_isDone(const runtime_Coroutine *coroutine)
{
    return coroutine == NULL || coroutine->context == NULL ||
           coroutine->context->is_end != 0;
}

void runtime_Coroutine_destroy(runtime_Coroutine *coroutine)
{
    if (coroutine == NULL) {
        return;
    }
    if (coroutine->context != NULL) {
        aco_destroy(coroutine->context);
    }
    free(coroutine);
}
