// Stand-ins for the Apple parts, to test the engine on a Linux computer.
#include <stdio.h>
#include "kl_internal.h"
void kl_dns_config(char *out, size_t size) {
    FILE *f = fopen("/etc/resolv.conf", "r");
    size_t n = f ? fread(out, 1, size - 1, f) : 0;
    out[n] = 0;
    if (f) fclose(f);
}
void kl_register_devices(void) {}
