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

// The description of `kestrelFamily` in KestrelWidgets.swift. build.sh finds its
// name, because the compiler makes it up.
extern const char family_description __asm(FAMILY_SYMBOL);

// These names are part of WidgetKit's and SwiftUI's fixed interface.
static struct { const char *name; const void *mine; void *theirs; } stand_ins[] = {
    { "$s9WidgetKit19StaticConfigurationV4kind8provider7contentACyxGSS_qd__x5EntryQyd__ctcAA16TimelineProviderRd__lufC", kestrel_widgets_static },
    { "$s9WidgetKit19IntentConfigurationV4kind6intent8provider7contentACyxq_GSS_xmqd__q_5EntryQyd__ctc0C0Qyd__RszAA0C16TimelineProviderRd__lufC", kestrel_widgets_intent },
    { "$s9WidgetKit22AppIntentConfigurationV4kind6intent8provider7contentACyxq_GSS_xmqd__q_5EntryQyd__ctc0D0Qyd__RszAA0cD16TimelineProviderRd__lufC", kestrel_widgets_appintent },
    { "$s7SwiftUI4ViewPAAE19containerBackground_3forQrqd___AA09ContainerE9PlacementVtAA10ShapeStyleRd__lF", kestrel_widgets_background_style },
    { "$s7SwiftUI4ViewPAAE19containerBackground3for9alignment7contentQrAA09ContainerE9PlacementV_AA9AlignmentVqd__yXEtAaBRd__lF", kestrel_widgets_background_view },
    // `\.widgetFamily` can only be set by WidgetKit, so widgets read ours.
    { "$s7SwiftUI17EnvironmentValuesV9WidgetKitE12widgetFamilyAD0eH0OvpMV", &family_description },
};
enum { stand_in_count = sizeof stand_ins / sizeof *stand_ins };

static int find(const void *theirs) {
    for (int i = 0; i < stand_in_count; i++) if (theirs && stand_ins[i].theirs == theirs) return i;
    return -1;
}

/// Returns how many calls were pointed here.
int kestrel_widgets_hook(const struct mach_header_64 *header, log_fn log) {
    int count = 0;
    for (int i = 0; i < stand_in_count; i++) {
        stand_ins[i].theirs = dlsym(RTLD_DEFAULT, stand_ins[i].name);
        if (log && !stand_ins[i].theirs) { log("missing here:"); log(stand_ins[i].name); }
    }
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
                int found = find(slots[k]);
                if (found < 0) continue;
                vm_address_t page = (vm_address_t)&slots[k] & ~(vm_page_size - 1);
                if (vm_protect(mach_task_self(), page, vm_page_size, false, VM_PROT_READ | VM_PROT_WRITE | VM_PROT_COPY) != KERN_SUCCESS) continue;
                slots[k] = (void *)stand_ins[found].mine;
                count++;
                if (log) { log("hooked:"); log(stand_ins[found].name); }
            }
        }
    }
    return count;
}
