#include "panthx/server.h"

#include <errno.h>
#include <string.h>

#include "config/config.h"
#include "server/server.h"

int panthx_Server_run(const panthx_ServerConfig *config)
{
    config_Config internal_config;
    size_t address_length;

    if (config == NULL || config->listen_address == NULL ||
        config->should_stop == NULL || config->listen_port == 0u ||
        config->max_connections == 0u || config->max_connections > 65536u) {
        errno = EINVAL;
        return -1;
    }
    address_length = strlen(config->listen_address);
    if (address_length == 0u || address_length >= sizeof(internal_config.listen_address)) {
        errno = EINVAL;
        return -1;
    }

    config_Config_defaults(&internal_config);
    memcpy(internal_config.listen_address, config->listen_address, address_length + 1u);
    internal_config.listen_port = config->listen_port;
    internal_config.max_connections = config->max_connections;
    return server_Server_run(&internal_config, config->should_stop, config->stop_context);
}
