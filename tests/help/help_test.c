#include <stdbool.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>

// Accept both Windows and POSIX line endings, but preserve final newlines.
static int readChar(FILE *stream)
{
    int ch = fgetc(stream);
    return ch == '\r' && fgetc(stream) == '\n' ? '\n' : ch;
}

// A null fixture means the stream must be empty.
static bool matches(const char *path, const char *fixture)
{
    FILE *actual = fopen(path, "rb");
    if (!actual) {
        fprintf(stderr, "[ERROR] Cannot open captured output: %s\n", path);
        return false;
    }
    FILE *expected = fixture ? fopen(fixture, "rb") : NULL;
    bool match = false;
    if (fixture && !expected) {
        fprintf(stderr, "[ERROR] Cannot open fixture: %s\n", fixture);
    } else {
        int got, want;
        do {
            got = readChar(actual);
            want = expected ? readChar(expected) : EOF;
        } while (got == want && got != EOF && got != '\r');
        match = got == EOF && want == EOF && !ferror(actual) && (!expected || !ferror(expected));
    }
    if (expected && fclose(expected) != 0) {
        match = false;
    }
    if (fclose(actual) != 0) {
        match = false;
    }
    return match;
}

int main(int argc, char *argv[])
{
    if (argc != 6 || (strcmp(argv[1], "y") && strcmp(argv[1], "n")) ||
        (strcmp(argv[2], "help") && strcmp(argv[2], "invalid"))) {
        fprintf(stderr, "[ERROR] Usage: cli_test y|n help|invalid STATUS STDOUT STDERR\n");
        return EXIT_FAILURE;
    }

    bool enabled = strcmp(argv[1], "y") == 0;
    bool help = strcmp(argv[2], "help") == 0;
    char *end;
    long status = strtol(argv[3], &end, 10);
    // Shell launch failures and signals must not count as expected rejections.
    if (end == argv[3] || *end || status < 0 || status >= 126 ||
        (status == 0) != (enabled && help)) {
        fprintf(stderr, "[ERROR] Unexpected CLI exit status: %s\n", argv[3]);
        return EXIT_FAILURE;
    }
    if (!matches(argv[4], enabled && help ? "tests/help/fixtures/expected-output.txt" : NULL)) {
        fprintf(stderr, "[ERROR] Unexpected CLI stdout.\n");
        return EXIT_FAILURE;
    }
    if (!matches(argv[5], enabled && !help ? "tests/help/fixtures/invalid-arguments.txt" : NULL)) {
        fprintf(stderr, "[ERROR] Unexpected CLI stderr.\n");
        return EXIT_FAILURE;
    }
    return EXIT_SUCCESS;
}
