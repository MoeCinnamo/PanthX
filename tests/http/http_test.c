#include <arpa/inet.h>
#include <errno.h>
#include <netinet/in.h>
#include <signal.h>
#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/socket.h>
#include <sys/types.h>
#include <sys/time.h>
#include <sys/wait.h>
#include <time.h>
#include <unistd.h>

static int test_writeAll(int descriptor, const char *data, size_t length)
{
    size_t sent = 0u;

    while (sent < length) {
        ssize_t result = write(descriptor, data + sent, length - sent);

        if (result > 0) {
            sent += (size_t)result;
        } else if (result < 0 && errno == EINTR) {
            continue;
        } else {
            return -1;
        }
    }
    return 0;
}

static int test_readMalformedRequest(char *request, size_t capacity)
{
    static const char terminator[] = "\r\n\r\n";
    FILE *fixture = fopen("tests/http/fixtures/malformed-request.txt", "rb");
    size_t used;
    int failed;

    if (fixture == NULL) {
        return -1;
    }
    used = fread(request, 1u, capacity, fixture);
    failed = ferror(fixture);
    if (used > 0u && request[used - 1u] == '\n') {
        used--;
    }
    if (fclose(fixture) != 0 || failed || used + sizeof(terminator) > capacity) {
        errno = EIO;
        return -1;
    }
    memcpy(request + used, terminator, sizeof(terminator));
    return 0;
}

static int test_findPort(uint16_t *port)
{
    struct sockaddr_in address;
    socklen_t address_length = sizeof(address);
    int descriptor = socket(AF_INET, SOCK_STREAM, 0);

    if (descriptor < 0) {
        return -1;
    }
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = 0;
    if (bind(descriptor, (struct sockaddr *)&address, sizeof(address)) < 0 ||
        getsockname(descriptor, (struct sockaddr *)&address, &address_length) < 0) {
        int saved_errno = errno;
        (void)close(descriptor);
        errno = saved_errno;
        return -1;
    }
    *port = ntohs(address.sin_port);
    (void)close(descriptor);
    return 0;
}

static int test_connect(uint16_t port)
{
    struct sockaddr_in address;
    int descriptor = socket(AF_INET, SOCK_STREAM, 0);

    if (descriptor < 0) {
        return -1;
    }
    memset(&address, 0, sizeof(address));
    address.sin_family = AF_INET;
    address.sin_addr.s_addr = htonl(INADDR_LOOPBACK);
    address.sin_port = htons(port);
    if (connect(descriptor, (struct sockaddr *)&address, sizeof(address)) < 0) {
        int saved_errno = errno;
        (void)close(descriptor);
        errno = saved_errno;
        return -1;
    }
    return descriptor;
}

static int test_waitForServer(uint16_t port)
{
    struct timespec delay = {0, 10000000L};
    unsigned int attempt;

    for (attempt = 0u; attempt < 200u; attempt++) {
        int descriptor = test_connect(port);

        if (descriptor >= 0) {
            (void)close(descriptor);
            return 0;
        }
        (void)nanosleep(&delay, NULL);
    }
    errno = ETIMEDOUT;
    return -1;
}

static bool test_exchange(uint16_t port, const char *request,
                          const char *status, const char *body,
                          bool expect_empty_body)
{
    struct timeval timeout = {2, 0};
    char response[8192];
    size_t used = 0u;
    int descriptor = test_connect(port);

    if (descriptor < 0) {
        return false;
    }
    if (setsockopt(descriptor, SOL_SOCKET, SO_RCVTIMEO,
                   &timeout, sizeof(timeout)) < 0 ||
        test_writeAll(descriptor, request, strlen(request)) < 0 ||
        shutdown(descriptor, SHUT_WR) < 0) {
        (void)close(descriptor);
        return false;
    }
    while (used + 1u < sizeof(response)) {
        ssize_t received = read(descriptor, response + used, sizeof(response) - used - 1u);

        if (received > 0) {
            used += (size_t)received;
        } else if (received == 0) {
            break;
        } else if (errno != EINTR) {
            (void)close(descriptor);
            return false;
        }
    }
    (void)close(descriptor);
    response[used] = '\0';
    if (strstr(response, status) == NULL) {
        return false;
    }
    if (expect_empty_body) {
        char *body_start = strstr(response, "\r\n\r\n");
        return body_start != NULL && body_start[4] == '\0';
    }
    return body == NULL || strstr(response, body) != NULL;
}

static int test_stopServer(pid_t child)
{
    int status;
    pid_t waited;

    if (kill(child, SIGTERM) < 0 && errno != ESRCH) {
        (void)fprintf(stderr, "[ERROR] Could not stop HTTP server: %s\n", strerror(errno));
        return -1;
    }
    do {
        waited = waitpid(child, &status, 0);
    } while (waited < 0 && errno == EINTR);
    if (waited != child || !WIFEXITED(status) || WEXITSTATUS(status) != 0) {
        (void)fprintf(stderr, "[ERROR] HTTP server did not shut down cleanly.\n");
        return -1;
    }
    return 0;
}

int main(int argc, char *argv[])
{
    char config_path[] = "build_test/http-config-XXXXXX";
    char config_data[256];
    char malformed_request[64];
    uint16_t port;
    int config_descriptor;
    int config_length;
    pid_t child;
    bool ok = true;

    if (argc != 2) {
        (void)fprintf(stderr, "[ERROR] Usage: http_test SERVER_BINARY\n");
        return EXIT_FAILURE;
    }
    if (test_findPort(&port) < 0) {
        (void)fprintf(stderr, "[ERROR] Could not find a test port: %s\n", strerror(errno));
        return EXIT_FAILURE;
    }
    if (test_readMalformedRequest(malformed_request, sizeof(malformed_request)) < 0) {
        (void)fprintf(stderr, "[ERROR] Could not read malformed HTTP fixture.\n");
        return EXIT_FAILURE;
    }
    config_descriptor = mkstemp(config_path);
    if (config_descriptor < 0) {
        (void)fprintf(stderr, "[ERROR] Could not create test configuration: %s\n",
                       strerror(errno));
        return EXIT_FAILURE;
    }
    config_length = snprintf(config_data, sizeof(config_data),
                             "{\n"
                             "  \"server_ListenAddress\": \"127.0.0.1\",\n"
                             "  \"server_ListenPort\": %u,\n"
                             "  \"server_MaxConnections\": 32\n"
                             "}\n",
                             (unsigned int)port);
    if (config_length < 0 || (size_t)config_length >= sizeof(config_data) ||
        test_writeAll(config_descriptor, config_data, (size_t)config_length) < 0) {
        (void)close(config_descriptor);
        (void)unlink(config_path);
        (void)fprintf(stderr, "[ERROR] Could not write test configuration.\n");
        return EXIT_FAILURE;
    }
    if (close(config_descriptor) < 0) {
        (void)unlink(config_path);
        (void)fprintf(stderr, "[ERROR] Could not close test configuration.\n");
        return EXIT_FAILURE;
    }

    child = fork();
    if (child < 0) {
        (void)unlink(config_path);
        (void)fprintf(stderr, "[ERROR] Could not start HTTP server process.\n");
        return EXIT_FAILURE;
    }
    if (child == 0) {
        execl(argv[1], argv[1], "--config", config_path, (char *)NULL);
        _exit(127);
    }
    if (test_waitForServer(port) < 0) {
        (void)fprintf(stderr, "[ERROR] HTTP server did not become ready: %s\n",
                       strerror(errno));
        ok = false;
    } else {
        ok = test_exchange(port, "GET /health HTTP/1.1\r\nHost: localhost\r\n\r\n",
                           "HTTP/1.1 200 OK", "ok\n", false) &&
             test_exchange(port, "GET / HTTP/1.1\r\nHost: localhost\r\n\r\n",
                           "HTTP/1.1 200 OK", "PanthX\n", false) &&
             test_exchange(port, "GET /missing HTTP/1.1\r\nHost: localhost\r\n\r\n",
                           "HTTP/1.1 404 Not Found", "Not Found\n", false) &&
             test_exchange(port, "POST /health HTTP/1.1\r\nHost: localhost\r\n\r\n",
                           "HTTP/1.1 405 Method Not Allowed", "Method Not Allowed\n", false) &&
             test_exchange(port, "HEAD /health HTTP/1.1\r\nHost: localhost\r\n\r\n",
                           "HTTP/1.1 200 OK", NULL, true) &&
             test_exchange(port, malformed_request, "HTTP/1.1 400 Bad Request",
                           "Bad Request\n", false);
    }
    if (test_stopServer(child) < 0) {
        ok = false;
    }
    (void)unlink(config_path);
    if (!ok) {
        (void)fprintf(stderr, "[ERROR] HTTP black-box checks failed.\n");
        return EXIT_FAILURE;
    }
    (void)puts("[INFO] HTTP black-box checks passed.");
    return EXIT_SUCCESS;
}
