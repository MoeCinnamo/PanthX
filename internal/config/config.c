#include "config/config.h"

#include <stdarg.h>
#include <stdio.h>
#include <string.h>

#include "yyjson.h"

enum {
    CONFIG_FIELD_ADDRESS = 1u << 0,
    CONFIG_FIELD_PORT = 1u << 1,
    CONFIG_FIELD_MAX_CONNECTIONS = 1u << 2,
    CONFIG_MAX_CONNECTIONS = 65536u
};

static void config_config_setError(char *error, size_t capacity, const char *format, ...)
{
    va_list args;

    if (error == NULL || capacity == 0u) {
        return;
    }
    va_start(args, format);
    (void)vsnprintf(error, capacity, format, args);
    va_end(args);
}

static int config_config_keyEquals(const yyjson_val *key, const char *expected)
{
    size_t expected_length = strlen(expected);

    return yyjson_get_len(key) == expected_length &&
           memcmp(yyjson_get_str(key), expected, expected_length) == 0;
}

void config_Config_defaults(config_Config *cfg)
{
    if (cfg == NULL) {
        return;
    }
    (void)snprintf(cfg->listen_address, sizeof(cfg->listen_address), "%s", "127.0.0.1");
    cfg->listen_port = 8080u;
    cfg->max_connections = 1024u;
}

int config_Config_load(config_Config *cfg, const char *path, char *error, size_t error_capacity)
{
    yyjson_read_err read_error;
    yyjson_doc *document;
    yyjson_val *root;
    yyjson_val *key;
    config_Config candidate;
    unsigned int seen = 0u;
    yyjson_obj_iter iterator;

    if (cfg == NULL || path == NULL) {
        config_config_setError(error, error_capacity, "Configuration output and path are required.");
        return -1;
    }

    document = yyjson_read_file(path, YYJSON_READ_NOFLAG, NULL, &read_error);
    if (document == NULL) {
        config_config_setError(error, error_capacity, "Cannot read JSON configuration: %s",
                               read_error.msg != NULL ? read_error.msg : "invalid input");
        return -1;
    }

    root = yyjson_doc_get_root(document);
    if (!yyjson_is_obj(root)) {
        config_config_setError(error, error_capacity, "The configuration root must be a JSON object.");
        yyjson_doc_free(document);
        return -1;
    }

    config_Config_defaults(&candidate);
    iterator = yyjson_obj_iter_with(root);
    while ((key = yyjson_obj_iter_next(&iterator)) != NULL) {
        yyjson_val *value = yyjson_obj_iter_get_val(key);
        unsigned int field;

        if (config_config_keyEquals(key, "server_ListenAddress")) {
            field = CONFIG_FIELD_ADDRESS;
            if (seen & field) {
                config_config_setError(error, error_capacity, "Duplicate configuration key: server_ListenAddress.");
                yyjson_doc_free(document);
                return -1;
            }
            seen |= field;
            if (!yyjson_is_str(value) || yyjson_get_len(value) == 0u ||
                yyjson_get_len(value) >= sizeof(candidate.listen_address) ||
                memchr(yyjson_get_str(value), '\0', yyjson_get_len(value)) != NULL) {
                config_config_setError(error, error_capacity,
                                       "server_ListenAddress must be a non-empty string shorter than %u bytes.",
                                       (unsigned int)sizeof(candidate.listen_address));
                yyjson_doc_free(document);
                return -1;
            }
            memcpy(candidate.listen_address, yyjson_get_str(value), yyjson_get_len(value));
            candidate.listen_address[yyjson_get_len(value)] = '\0';
        } else if (config_config_keyEquals(key, "server_ListenPort")) {
            uint64_t port;

            field = CONFIG_FIELD_PORT;
            if (seen & field) {
                config_config_setError(error, error_capacity, "Duplicate configuration key: server_ListenPort.");
                yyjson_doc_free(document);
                return -1;
            }
            seen |= field;
            if (!yyjson_is_uint(value)) {
                config_config_setError(error, error_capacity, "server_ListenPort must be an unsigned integer.");
                yyjson_doc_free(document);
                return -1;
            }
            port = yyjson_get_uint(value);
            if (port == 0u || port > 65535u) {
                config_config_setError(error, error_capacity, "server_ListenPort must be between 1 and 65535.");
                yyjson_doc_free(document);
                return -1;
            }
            candidate.listen_port = (uint16_t)port;
        } else if (config_config_keyEquals(key, "server_MaxConnections")) {
            uint64_t maximum;

            field = CONFIG_FIELD_MAX_CONNECTIONS;
            if (seen & field) {
                config_config_setError(error, error_capacity,
                                       "Duplicate configuration key: server_MaxConnections.");
                yyjson_doc_free(document);
                return -1;
            }
            seen |= field;
            if (!yyjson_is_uint(value)) {
                config_config_setError(error, error_capacity,
                                       "server_MaxConnections must be an unsigned integer.");
                yyjson_doc_free(document);
                return -1;
            }
            maximum = yyjson_get_uint(value);
            if (maximum == 0u || maximum > CONFIG_MAX_CONNECTIONS) {
                config_config_setError(error, error_capacity,
                                       "server_MaxConnections must be between 1 and %u.",
                                       CONFIG_MAX_CONNECTIONS);
                yyjson_doc_free(document);
                return -1;
            }
            candidate.max_connections = (size_t)maximum;
        } else {
            config_config_setError(error, error_capacity, "Unknown configuration key: %.*s.",
                                   (int)yyjson_get_len(key), yyjson_get_str(key));
            yyjson_doc_free(document);
            return -1;
        }
    }

    yyjson_doc_free(document);
    *cfg = candidate;
    if (error != NULL && error_capacity > 0u) {
        error[0] = '\0';
    }
    return 0;
}
