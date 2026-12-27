//
//  hooks.c
//  Kestrel OS
//
//  Points a widget extension's calls to a few of WidgetKit's and SwiftUI's
//  functions at KestrelWidgets.swift. Only that one image's own table of
//  imported functions changes, so the app and the system keep the originals.
//
#include <dlfcn.h>
#include <mach-o/getsect.h>
#include <mach-o/loader.h>
#include <mach/mach.h>
#include <stdbool.h>
#include <stdio.h>
#include <string.h>

typedef void (*log_fn)(const char *);

extern void kestrel_widgets_static(void);
extern void kestrel_widgets_intent(void);
extern void kestrel_widgets_appintent(void);
extern void kestrel_widgets_background_style(void);
extern void kestrel_widgets_background_view(void);

static const struct { const char *starts, *has; void *mine; } stand_ins[] = {
    { "$s9WidgetKit19StaticConfigurationV4kind8provider7content", "fC", kestrel_widgets_static },
    { "$s9WidgetKit19IntentConfigurationV4kind6intent8provider7content", "fC", kestrel_widgets_intent },
    { "$s9WidgetKit22AppIntentConfigurationV4kind6intent8provider7content", "fC", kestrel_widgets_appintent },
    { "$s7SwiftUI4View", "containerBackground_3for", kestrel_widgets_background_style },
    { "$s7SwiftUI4View", "containerBackground3for9alignment7content", kestrel_widgets_background_view },
};

static bool ends(const char *text, const char *with) {
    size_t a = strlen(text), b = strlen(with);
    return a >= b && strcmp(text + a - b, with) == 0;
}

static void *stand_in(const char *name) {
    // Functions end in F or fC. The rest are descriptions of types.
    if (!ends(name, "F") && !ends(name, "fC")) return NULL;
    for (size_t i = 0; i < sizeof stand_ins / sizeof *stand_ins; i++) {
        if (strncmp(name, stand_ins[i].starts, strlen(stand_ins[i].starts)) == 0 && strstr(name, stand_ins[i].has)) return stand_ins[i].mine;
    }
    return NULL;
}

/// Returns how many calls were pointed here.
int kestrel_widgets_hook(const struct mach_header_64 *header, log_fn log) {
    int count = 0;
    const struct load_command *command = (const void *)(header + 1);
    for (uint32_t i = 0; i < header->ncmds; i++, command = (const void *)((const char *)command + command->cmdsize)) {
        if (command->cmd != LC_SEGMENT_64) continue;
        const struct segment_command_64 *segment = (const void *)command;
        const struct section_64 *sections = (const void *)(segment + 1);
        for (uint32_t j = 0; j < segment->nsects; j++) {
            uint32_t type = sections[j].flags & SECTION_TYPE;
            if (type != S_NON_LAZY_SYMBOL_POINTERS && type != S_LAZY_SYMBOL_POINTERS) continue;
            char sectname[17] = "", segname[17] = "";
            memcpy(sectname, sections[j].sectname, 16);
            memcpy(segname, sections[j].segname, 16);
            unsigned long size = 0;
            void **slots = (void **)getsectiondata(header, segname, sectname, &size);
            for (unsigned long k = 0; slots && k < size / sizeof(void *); k++) {
                Dl_info info;
                if (!slots[k] || !dladdr(slots[k], &info) || !info.dli_sname || info.dli_saddr != slots[k]) continue;
                void *mine = stand_in(info.dli_sname);
                if (!mine) {
                    if (log && (strstr(info.dli_sname, "ConfigurationV4kind") || strstr(info.dli_sname, "containerBackground"))) {
                        char text[400];
                        snprintf(text, sizeof text, "not hooked: %s", info.dli_sname);
                        log(text);
                    }
                    continue;
                }
                vm_address_t page = (vm_address_t)&slots[k] & ~(vm_page_size - 1);
                if (vm_protect(mach_task_self(), page, vm_page_size, false, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) continue;
                slots[k] = mine;
                count++;
                if (log) {
                    char text[400];
                    snprintf(text, sizeof text, "hooked: %s", info.dli_sname);
                    log(text);
                }
            }
        }
    }
    return count;
}
