#ifndef PANTHX_RUNTIME_COROUTINE_H
#define PANTHX_RUNTIME_COROUTINE_H

typedef struct runtime_CoroutineScheduler runtime_CoroutineScheduler;
typedef struct runtime_Coroutine runtime_Coroutine;
typedef void (*runtime_CoroutineEntry)(void *argument);

// Create a scheduler owned by the calling thread. Return 0 or -1 with errno set.
int runtime_CoroutineScheduler_create(runtime_CoroutineScheduler **scheduler);

// Destroy a scheduler after all of its coroutines have been destroyed.
void runtime_CoroutineScheduler_destroy(runtime_CoroutineScheduler *scheduler);

// Create a suspended coroutine owned by scheduler. Return 0 or -1 with errno set.
int runtime_Coroutine_create(runtime_CoroutineScheduler *scheduler,
                             runtime_CoroutineEntry entry, void *argument,
                             runtime_Coroutine **coroutine);

// Resume a suspended coroutine on its owning thread. Return 0 or -1 with errno set.
int runtime_Coroutine_resume(runtime_Coroutine *coroutine);

// Yield the current coroutine to its scheduler. Return 0 or -1 with errno set.
int runtime_Coroutine_yield(runtime_Coroutine *coroutine);

// Report whether a coroutine entry function has returned.
int runtime_Coroutine_isDone(const runtime_Coroutine *coroutine);

// Destroy a suspended or completed coroutine.
void runtime_Coroutine_destroy(runtime_Coroutine *coroutine);

#endif
