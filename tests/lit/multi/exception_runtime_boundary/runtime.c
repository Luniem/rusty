#include <dlfcn.h>
#include <pthread.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>

// A minimal runtime: it loads the ST code as a shared library and runs each program as a task on a
// thread of its own. After each cycle the task takes a pending exception.

typedef struct {
    int32_t nCode;
    char sMessage[81];
    char sPouName[65];
    uint32_t nLine;
} EXCEPTION;

typedef struct {
    int32_t code;
    int32_t started;
    int32_t finished;
} Failing;

typedef struct {
    int32_t started;
    int32_t finished;
} Working;

static void (*failing)(Failing *);
static void (*working)(Working *);
static int (*exception_take)(EXCEPTION *);
static Failing *failing_instance;
static Working *working_instance;

static void *load(void *library, const char *name) {
    void *symbol = dlsym(library, name);
    if (!symbol) {
        fprintf(stderr, "dlsym %s: %s\n", name, dlerror());
    }
    return symbol;
}

static void report(const char *task, int pending, EXCEPTION *exception) {
    if (pending) {
        printf("%s: exception %d '%s' in %s at line %u\n", task, exception->nCode, exception->sMessage,
               exception->sPouName, exception->nLine);
    } else {
        printf("%s: no exception\n", task);
    }
}

// The other task runs while the first one still has an exception pending
static void *working_task(void *unused) {
    EXCEPTION exception;
    working(working_instance);
    report("working task", exception_take(&exception), &exception);
    printf("working task: started %d finished %d\n", working_instance->started, working_instance->finished);
    return NULL;
}

int main(int argc, char **argv) {
    void *library = dlopen(argv[1], RTLD_NOW);
    if (!library) {
        fprintf(stderr, "dlopen: %s\n", dlerror());
        return 1;
    }
    *(void **)&failing = load(library, "failing");
    *(void **)&working = load(library, "working");
    *(void **)&exception_take = load(library, "__exception_take");
    failing_instance = load(library, "failing_instance");
    working_instance = load(library, "working_instance");
    if (!failing || !working || !exception_take || !failing_instance || !working_instance) {
        return 1;
    }

    // Cycle 1 of the failing task ends with an exception
    EXCEPTION exception;
    failing_instance->code = 7;
    failing(failing_instance);

    // The flag is thread-local, so the working task on another thread does not see it
    pthread_t thread;
    pthread_create(&thread, NULL, working_task, NULL);
    pthread_join(thread, NULL);

    report("failing task", exception_take(&exception), &exception);
    printf("failing task: started %d finished %d\n", failing_instance->started, failing_instance->finished);

    // After the take, cycle 2 runs normally
    failing_instance->code = 0;
    failing(failing_instance);
    report("failing task", exception_take(NULL), &exception);
    printf("failing task: started %d finished %d\n", failing_instance->started, failing_instance->finished);

    dlclose(library);
    return 0;
}
