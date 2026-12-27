//
//  KestrelLinux.h
//  Kestrel OS
//
//  The Linux engine: iSH's user-mode x86 emulator and kernel (GPL-3.0,
//  https://github.com/ish-app/ish) behind a small C interface. It runs real
//  Alpine Linux programs inside a normal app. It is not a jailbreak and has
//  no access to iPadOS beyond the app's own storage and network.
//
//  Built by Linux/build.sh into KestrelLinux.framework, which Kestrel OS
//  opens at run time.
//
#ifndef KESTREL_LINUX_H
#define KESTREL_LINUX_H

#include <stdbool.h>
#include <stddef.h>
#include <stdint.h>

#ifdef __cplusplus
extern "C" {
#endif

#define KL_EXPORT __attribute__((visibility("default")))

/// Grows whenever a function below changes shape.
#define KL_API_VERSION 1

typedef struct kl_session kl_session;

/// Output is waiting: call kl_session_read. Comes from any thread.
typedef void (*kl_ready_fn)(void *context);
/// The session's first program ended. Comes from any thread, once.
typedef void (*kl_exit_fn)(void *context, int code);
/// A program wrote a line to /dev/kestrel. Comes from any thread.
typedef void (*kl_request_fn)(const char *line);
/// Import and export progress from 0 to 1. Return false to stop.
typedef bool (*kl_progress_fn)(void *context, double fraction);

KL_EXPORT int kl_api_version(void);
/// The iSH commit this was built from.
KL_EXPORT const char *kl_engine_version(void);

/// Unpacks a root filesystem (.tar.gz) into `folder`, which must not exist yet.
/// On failure returns false and fills `error`.
KL_EXPORT bool kl_import(const char *archive, const char *folder, kl_progress_fn progress, void *context,
                         char *error, size_t error_size);
/// Packs the filesystem in `folder` into a .tar.gz. Linux must not be running.
KL_EXPORT bool kl_export(const char *folder, const char *archive, kl_progress_fn progress, void *context,
                         char *error, size_t error_size);

/// Starts Linux on the filesystem in `folder`. Works once per launch of the
/// app. `share` is a folder of the app shown at /mnt/kestrel, or NULL.
/// Returns 0, or a negative Linux error number.
KL_EXPORT int kl_boot(const char *folder, const char *share, const char *socket_prefix, const char *hostname);
KL_EXPORT bool kl_is_running(void);
/// True once Linux has shut down (its init ended). It can't start again
/// until the app is opened again.
KL_EXPORT bool kl_has_halted(void);
KL_EXPORT void kl_set_request_handler(kl_request_fn handler);

/// Writes a file inside the running system.
KL_EXPORT int kl_write_file(const char *path, const void *data, size_t size, int mode);
/// Points Linux at the DNS servers the device uses now.
KL_EXPORT void kl_refresh_dns(void);

/// Opens a terminal and runs a program in it. `argv` and `envp` end with NULL.
KL_EXPORT kl_session *kl_session_open(const char *const *argv, const char *const *envp, const char *cwd,
                                      int columns, int rows, kl_ready_fn ready, kl_exit_fn exited,
                                      void *context, int *error);
/// Takes up to `size` bytes of output. Returns 0 when there is none now.
KL_EXPORT size_t kl_session_read(kl_session *session, void *buffer, size_t size);
/// Types into the terminal. Never blocks for long; returns how much was taken.
KL_EXPORT size_t kl_session_write(kl_session *session, const void *data, size_t size);
KL_EXPORT void kl_session_resize(kl_session *session, int columns, int rows);
/// Hangs up and forgets the session. Don't use it afterwards. No callback
/// comes after this returns.
KL_EXPORT void kl_session_close(kl_session *session);

#ifdef __cplusplus
}
#endif

#endif
