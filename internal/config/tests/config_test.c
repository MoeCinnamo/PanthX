#include "config/config.h"

#include <assert.h>
#include <stdlib.h>
#include <string.h>

int main(void)
{
    config_Config config;
    char error[256];

    config_Config_defaults(&config);
    assert(strcmp(config.listen_address, "127.0.0.1") == 0);
    assert(config.listen_port == 8080u);
    assert(config.max_connections == 1024u);

    assert(config_Config_load(&config, "internal/config/tests/fixtures/valid.json",
                              error, sizeof(error)) == 0);
    assert(strcmp(config.listen_address, "127.0.0.1") == 0);
    assert(config.listen_port == 18080u);
    assert(config.max_connections == 16u);

    config.listen_port = 8123u;
    assert(config_Config_load(&config, "internal/config/tests/fixtures/duplicate.json",
                              error, sizeof(error)) < 0);
    assert(config.listen_port == 8123u);
    assert(error[0] != '\0');

    assert(config_Config_load(&config, "internal/config/tests/fixtures/unknown.json",
                              error, sizeof(error)) < 0);
    assert(config.listen_port == 8123u);
    assert(config_Config_load(&config, "internal/config/tests/fixtures/invalid.json",
                              error, sizeof(error)) < 0);
    assert(config.listen_port == 8123u);
    return EXIT_SUCCESS;
}
