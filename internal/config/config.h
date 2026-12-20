#ifndef PANTHX_CONFIG_CONFIG_H
#define PANTHX_CONFIG_CONFIG_H

#include <stddef.h>
#include <stdint.h>

#define CONFIG_CONFIG_ADDRESS_CAPACITY 256u

typedef struct {
    char listen_address[CONFIG_CONFIG_ADDRESS_CAPACITY];
    uint16_t listen_port;
    size_t max_connections;
} config_Config;

// Initialize cfg with the built-in listener defaults. cfg must not be NULL.
void config_Config_defaults(config_Config *cfg);

// Parse a JSON file into cfg without changing it on failure.
// Return 0 on success or -1 for I/O, JSON, duplicate-key, unknown-key, or value errors.
int config_Config_load(config_Config *cfg, const char *path, char *error, size_t error_capacity);

#endif
