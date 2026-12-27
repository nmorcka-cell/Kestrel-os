//
//  kl_apple.m
//  Kestrel OS
//
//  The parts of the Linux engine that need Apple frameworks: DNS servers and
//  the clipboard. DNS follows iSH's app/AppDelegate.m.
//
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#include <arpa/inet.h>
#include <netdb.h>
#include <resolv.h>
#include <stdio.h>
#include <string.h>
#include "kl_internal.h"
#if TARGET_OS_IPHONE
#include "fs/devices.h"
#include "fs/dyndev.h"
#include "fs/path.h"
#include "kernel/fs.h"
extern struct dev_ops clipboard_dev;
#endif

void kl_dns_config(char *out, size_t size) {
    out[0] = '\0';
    size_t used = 0;
    int servers_written = 0;
    struct __res_state state;
    memset(&state, 0, sizeof(state));
    if (res_ninit(&state) == 0) {
        union res_sockaddr_union servers[8];
        int count = res_getservers(&state, servers, 8);
        for (int i = 0; i < count; i++) {
            if (servers[i].sin.sin_len == 0)
                continue;
            char address[NI_MAXHOST];
            if (getnameinfo((struct sockaddr *) &servers[i].sin, servers[i].sin.sin_len,
                            address, sizeof(address), NULL, 0, NI_NUMERICHOST) != 0)
                continue;
            int wrote = snprintf(out + used, size - used, "nameserver %s\n", address);
            if (wrote < 0 || (size_t) wrote >= size - used)
                break;
            used += (size_t) wrote;
            servers_written++;
        }
        res_ndestroy(&state);
    }
    // iPadOS keeps the servers to itself on some networks (a VPN, for one).
    if (servers_written == 0)
        snprintf(out, size, "nameserver 1.1.1.1\nnameserver 8.8.8.8\n");
}

void kl_register_devices(void) {
#if TARGET_OS_IPHONE
    if (dyn_dev_register(&clipboard_dev, DEV_CHAR, DYN_DEV_MAJOR, DEV_CLIPBOARD_MINOR) == 0)
        generic_mknodat(AT_PWD, "/dev/clipboard", S_IFCHR | 0666, dev_make(DYN_DEV_MAJOR, DEV_CLIPBOARD_MINOR));
#endif
}
