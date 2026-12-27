#ifndef KL_INTERNAL_H
#define KL_INTERNAL_H
#include <stddef.h>

/// Writes the text of /etc/resolv.conf for the device's DNS servers.
void kl_dns_config(char *out, size_t size);
/// Adds the devices that need Apple frameworks, like /dev/clipboard.
void kl_register_devices(void);

#endif
