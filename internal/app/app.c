#include "app/app.h"

#include <errno.h>
#include <signal.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

#include "config/config.h"
#ifdef PANTHX_HELP_ENABLED
#include "help/help.h"
#endif
#include "server/server.h"

static volatile sig_atomic_t app_shutdown_requested;

static void app_handleSignal(int signal_number)
{
    (void)signal_number;
    app_shutdown_requested = 1;
}

static int app_shouldStop(void *context)
{
    (void)context;
    return app_shutdown_requested != 0;
}

static int app_runServer(const config_Config *config)
{
    struct sigaction action;
    struct sigaction old_interrupt;
    struct sigaction old_terminate;
    int result;

    memset(&action, 0, sizeof(action));
    action.sa_handler = app_handleSignal;
    if (sigemptyset(&action.sa_mask) < 0 ||
        sigaction(SIGINT, &action, &old_interrupt) < 0) {
        (void)fprintf(stderr, "[ERROR] Cannot install SIGINT handler: %s\n", strerror(errno));
        return -1;
    }
    if (sigaction(SIGTERM, &action, &old_terminate) < 0) {
        int saved_errno = errno;
        (void)sigaction(SIGINT, &old_interrupt, NULL);
        errno = saved_errno;
        (void)fprintf(stderr, "[ERROR] Cannot install SIGTERM handler: %s\n", strerror(errno));
        return -1;
    }
    app_shutdown_requested = 0;
    result = server_Server_run(config, app_shouldStop, NULL);
    {
        int saved_errno = errno;
        (void)sigaction(SIGINT, &old_interrupt, NULL);
        (void)sigaction(SIGTERM, &old_terminate, NULL);
        errno = saved_errno;
    }
    return result;
}

int app_Main_run(int argc, char *argv[])
{
    config_Config config;
    char error[256];

#ifdef PANTHX_HELP_ENABLED
    if (help_Usage_isRequest(argc, argv)) {
        return help_Usage_printUsage(stdout) == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
    }
#else
    if (argc == 2 && (strcmp(argv[1], "help") == 0 ||
                      strcmp(argv[1], "-h") == 0 ||
                      strcmp(argv[1], "--help") == 0)) {
        return EXIT_FAILURE;
    }
#endif

    if (argc == 1) {
        config_Config_defaults(&config);
    } else if (argc == 3 && (strcmp(argv[1], "-c") == 0 ||
                             strcmp(argv[1], "--config") == 0)) {
        config_Config_defaults(&config);
        if (config_Config_load(&config, argv[2], error, sizeof(error)) != 0) {
            (void)fprintf(stderr, "[ERROR] %s\n", error);
            return EXIT_FAILURE;
        }
    } else {
#ifdef PANTHX_HELP_ENABLED
        (void)fputs("[ERROR] Invalid arguments. Try panthx --help.\n", stderr);
#endif
        return EXIT_FAILURE;
    }

    return app_runServer(&config) == 0 ? EXIT_SUCCESS : EXIT_FAILURE;
}
