//
//  kl.c
//  Kestrel OS
//
//  Glue between Kestrel OS and iSH's kernel. Written for Kestrel OS, modeled
//  on how iSH's own app starts it (app/AppDelegate.m, app/Terminal.m).
//  GPL-3.0 as part of iSH, AGPL-3.0 as part of Kestrel OS.
//
#include <errno.h>
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>

#include "kernel/calls.h"
#include "kernel/init.h"
#include "kernel/task.h"
#include "kernel/fs.h"
#include "kernel/errno.h"
#include "fs/dev.h"
#include "fs/devices.h"
#include "fs/dyndev.h"
#include "fs/path.h"
#include "fs/poll.h"
#include "fs/real.h"
#include "fs/tty.h"
#include "tools/fakefs.h"

#include "KestrelLinux.h"
#include "kl_internal.h"

#ifndef KL_ENGINE_VERSION
#define KL_ENGINE_VERSION "unknown"
#endif

extern const char *uname_version;
extern const char *uname_hostname_override;
extern const char *sock_tmp_prefix;
extern const char *proc_ish_version;

// iSH takes minors 0 and 1 for the clipboard and location.
#define DEV_KESTREL_MINOR 40

static pthread_mutex_t state_lock = PTHREAD_MUTEX_INITIALIZER;
static bool booted;
static bool halted;
static kl_request_fn request_handler;

int kl_api_version(void) { return KL_API_VERSION; }
const char *kl_engine_version(void) { return KL_ENGINE_VERSION; }

bool kl_is_running(void) {
    pthread_mutex_lock(&state_lock);
    bool running = booted && !halted;
    pthread_mutex_unlock(&state_lock);
    return running;
}

bool kl_has_halted(void) {
    pthread_mutex_lock(&state_lock);
    bool value = halted;
    pthread_mutex_unlock(&state_lock);
    return value;
}

void kl_set_request_handler(kl_request_fn handler) {
    pthread_mutex_lock(&state_lock);
    request_handler = handler;
    pthread_mutex_unlock(&state_lock);
}

// MARK: - Running kernel work off the caller's thread
//
// iSH keeps the current task in a thread-local variable and renames the
// thread it runs on, so everything that needs a task runs on its own thread.

struct job {
    int (*run)(void *);
    void *argument;
    int result;
};

static void *job_main(void *data) {
    struct job *job = data;
    job->result = job->run(job->argument);
    current = NULL;
    return NULL;
}

static int run_job(int (*run)(void *), void *argument) {
    struct job job = {.run = run, .argument = argument, .result = _EAGAIN};
    pthread_t thread;
    if (pthread_create(&thread, NULL, job_main, &job) != 0)
        return _EAGAIN;
    pthread_join(thread, NULL);
    return job.result;
}

// MARK: - Import and export

struct progress_box {
    kl_progress_fn report;
    void *context;
};

static void progress_step(void *cookie, double fraction, const char *UNUSED(message), bool *cancel) {
    struct progress_box *box = cookie;
    if (box->report != NULL && !box->report(box->context, fraction))
        *cancel = true;
}

static bool finish(bool ok, struct fakefsify_error *err, char *error, size_t error_size) {
    if (!ok && error != NULL && error_size > 0)
        snprintf(error, error_size, "%s", err->message != NULL ? err->message : "unknown error");
    free(ok ? NULL : err->message);
    return ok;
}

bool kl_import(const char *archive, const char *folder, kl_progress_fn progress, void *context,
               char *error, size_t error_size) {
    struct progress_box box = {progress, context};
    struct fakefsify_error err = {0};
    bool ok = fakefs_import(archive, folder, &err, (struct progress) {&box, progress_step});
    return finish(ok, &err, error, error_size);
}

bool kl_export(const char *folder, const char *archive, kl_progress_fn progress, void *context,
               char *error, size_t error_size) {
    struct progress_box box = {progress, context};
    struct fakefsify_error err = {0};
    bool ok = fakefs_export(folder, archive, &err, (struct progress) {&box, progress_step});
    return finish(ok, &err, error, error_size);
}

// MARK: - /dev/kestrel

static ssize_t request_write(struct fd *UNUSED(fd), const void *buf, size_t size) {
    char line[2048];
    size_t length = size < sizeof(line) - 1 ? size : sizeof(line) - 1;
    memcpy(line, buf, length);
    while (length > 0 && (line[length - 1] == '\n' || line[length - 1] == '\0'))
        length--;
    line[length] = '\0';
    pthread_mutex_lock(&state_lock);
    kl_request_fn handler = request_handler;
    pthread_mutex_unlock(&state_lock);
    if (handler != NULL && length > 0)
        handler(line);
    return size;
}

static ssize_t request_read(struct fd *UNUSED(fd), void *UNUSED(buf), size_t UNUSED(size)) { return 0; }
static int request_poll(struct fd *UNUSED(fd)) { return POLL_READ | POLL_WRITE; }

static struct dev_ops request_dev = {
    .fd.read = request_read,
    .fd.write = request_write,
    .fd.poll = request_poll,
};

// MARK: - Sessions

#define OUTPUT_LIMIT (1 << 18)

struct kl_session {
    pthread_mutex_t lock;
    pthread_cond_t drained;
    unsigned refs;      // one for the host, one for the terminal
    bool closed;        // the host let go
    bool told;          // ready was called and nothing was read since
    bool ended;         // exited was called
    char *data;
    size_t start, length, capacity;
    struct tty *tty;    // the host's own reference keeps this alive until close
    pid_t_ pid;
    kl_ready_fn ready;
    kl_exit_fn exited;
    void *context;
    struct kl_session *next;
};

static pthread_mutex_t sessions_lock = PTHREAD_MUTEX_INITIALIZER;
static struct kl_session *sessions;

/// The session whose terminal is being made on this thread.
static __thread struct kl_session *opening;
/// Set while the host types, when echoing must not wait for the host to read.
static __thread bool typing;

static void session_release(struct kl_session *session) {
    pthread_mutex_lock(&session->lock);
    bool last = --session->refs == 0;
    pthread_mutex_unlock(&session->lock);
    if (!last)
        return;
    pthread_mutex_destroy(&session->lock);
    pthread_cond_destroy(&session->drained);
    free(session->data);
    free(session);
}

static int terminal_init(struct tty *tty) {
    if (opening == NULL)
        return _EIO;
    pthread_mutex_lock(&opening->lock);
    opening->refs++;
    pthread_mutex_unlock(&opening->lock);
    tty->data = opening;
    return 0;
}

static int terminal_write(struct tty *tty, const void *buf, size_t size, bool UNUSED(blocking)) {
    struct kl_session *session = tty->data;
    pthread_mutex_lock(&session->lock);
    while (!typing && !session->closed && session->length > OUTPUT_LIMIT)
        pthread_cond_wait(&session->drained, &session->lock);
    if (session->closed) {
        pthread_mutex_unlock(&session->lock);
        return (int) size;
    }
    if (session->start + session->length + size > session->capacity) {
        // Move what is left to the front, and grow if that isn't enough.
        memmove(session->data, session->data + session->start, session->length);
        session->start = 0;
        if (session->length + size > session->capacity) {
            size_t capacity = session->capacity == 0 ? 1 << 14 : session->capacity;
            while (capacity < session->length + size)
                capacity *= 2;
            char *grown = realloc(session->data, capacity);
            if (grown == NULL) {
                pthread_mutex_unlock(&session->lock);
                return _ENOMEM;
            }
            session->data = grown;
            session->capacity = capacity;
        }
    }
    memcpy(session->data + session->start + session->length, buf, size);
    session->length += size;
    bool tell = !session->told;
    session->told = true;
    // Called with the lock held, so close can promise no callback after it.
    if (tell && session->ready != NULL)
        session->ready(session->context);
    pthread_mutex_unlock(&session->lock);
    return (int) size;
}

static void terminal_cleanup(struct tty *tty) {
    struct kl_session *session = tty->data;
    tty->data = NULL;
    if (session != NULL)
        session_release(session);
}

static const struct tty_driver_ops terminal_ops = {
    .init = terminal_init,
    .write = terminal_write,
    .cleanup = terminal_cleanup,
};
static struct tty_driver terminal_driver = {.ops = &terminal_ops};

// The console (/dev/console, /dev/tty1 and up) is where init and stray programs
// write. Nobody watches it, so it drops what it gets. Without a driver here,
// opening one of these would end the whole app.
static int console_write(struct tty *UNUSED(tty), const void *UNUSED(buf), size_t size, bool UNUSED(blocking)) {
    return (int) size;
}
static const struct tty_driver_ops console_ops = {.write = console_write};
DEFINE_TTY_DRIVER(console_driver, &console_ops, TTY_CONSOLE_MAJOR, 256);

/// iSH calls this, holding its process lock, when a whole process ends.
static void process_exited(struct task *task, int status) {
    if (task->pid == 1) {
        pthread_mutex_lock(&state_lock);
        halted = true;
        pthread_mutex_unlock(&state_lock);
    }
    int code = status & 0x7f ? 128 + (status & 0x7f) : (status >> 8) & 0xff;
    pthread_mutex_lock(&sessions_lock);
    for (struct kl_session *session = sessions; session != NULL; session = session->next) {
        // Threads end one by one; the hook runs once the last one has.
        if (session->pid != task->tgid && task->pid != 1)
            continue;
        pthread_mutex_lock(&session->lock);
        if (!session->ended && !session->closed) {
            session->ended = true;
            if (session->exited != NULL)
                session->exited(session->context, code);
        }
        pthread_mutex_unlock(&session->lock);
    }
    pthread_mutex_unlock(&sessions_lock);
}

/// Lays strings out one after another, each ending in NUL, with one more NUL last.
static bool pack(const char *const *list, char *out, size_t size, size_t *count) {
    size_t used = 0;
    *count = 0;
    for (; list != NULL && *list != NULL; list++) {
        size_t length = strlen(*list) + 1;
        if (used + length + 1 > size)
            return false;
        memcpy(out + used, *list, length);
        used += length;
        (*count)++;
    }
    out[used] = '\0';
    return true;
}

struct open_request {
    struct kl_session *session;
    const char *const *argv;
    const char *const *envp;
    const char *cwd;
    int columns, rows;
};

static int open_session(void *data) {
    struct open_request *request = data;
    struct kl_session *session = request->session;
    static char argv[1 << 14], envp[1 << 14]; // openings are one at a time
    size_t argc, envc;
    if (!pack(request->argv, argv, sizeof(argv), &argc) || !pack(request->envp, envp, sizeof(envp), &envc))
        return _E2BIG;
    if (argc == 0)
        return _EINVAL;

    int err = become_new_init_child();
    if (err < 0)
        return err;
    if (request->cwd != NULL) {
        struct fd *folder = generic_open(request->cwd, O_RDONLY_, 0);
        if (!IS_ERR(folder))
            fs_chdir(current->fs, folder);
    }

    opening = session;
    struct tty *tty = pty_open_fake(&terminal_driver);
    opening = NULL;
    if (IS_ERR(tty))
        return (int) PTR_ERR(tty);
    session->tty = tty; // pty_open_fake gave us a reference; close gives it back
    lock(&tty->lock);
    tty_set_winsize(tty, (struct winsize_) {.col = request->columns, .row = request->rows});
    unlock(&tty->lock);

    char path[32];
    snprintf(path, sizeof(path), "/dev/pts/%d", tty->num);
    err = create_stdio(path, TTY_PSEUDO_SLAVE_MAJOR, tty->num);
    if (err < 0)
        return err;
    err = do_execve(request->argv[0], argc, argv, envp);
    if (err < 0)
        return err;

    session->pid = current->pid;
    pthread_mutex_lock(&sessions_lock);
    session->next = sessions;
    sessions = session;
    pthread_mutex_unlock(&sessions_lock);
    task_start(current);
    return 0;
}

kl_session *kl_session_open(const char *const *argv, const char *const *envp, const char *cwd,
                            int columns, int rows, kl_ready_fn ready, kl_exit_fn exited,
                            void *context, int *error) {
    if (!kl_is_running()) {
        if (error != NULL)
            *error = _ENODEV;
        return NULL;
    }
    struct kl_session *session = calloc(1, sizeof(*session));
    if (session == NULL)
        return NULL;
    pthread_mutex_init(&session->lock, NULL);
    pthread_cond_init(&session->drained, NULL);
    session->refs = 1;
    session->ready = ready;
    session->exited = exited;
    session->context = context;

    static pthread_mutex_t one_at_a_time = PTHREAD_MUTEX_INITIALIZER;
    pthread_mutex_lock(&one_at_a_time);
    struct open_request request = {session, argv, envp, cwd, columns > 0 ? columns : 80, rows > 0 ? rows : 24};
    int err = run_job(open_session, &request);
    pthread_mutex_unlock(&one_at_a_time);
    if (error != NULL)
        *error = err;
    if (err < 0) {
        kl_session_close(session);
        return NULL;
    }
    return session;
}

size_t kl_session_read(kl_session *session, void *buffer, size_t size) {
    pthread_mutex_lock(&session->lock);
    size_t taken = session->length < size ? session->length : size;
    memcpy(buffer, session->data + session->start, taken);
    session->start += taken;
    session->length -= taken;
    if (session->length == 0) {
        session->start = 0;
        session->told = false;
    }
    pthread_cond_broadcast(&session->drained);
    pthread_mutex_unlock(&session->lock);
    return taken;
}

size_t kl_session_write(kl_session *session, const void *data, size_t size) {
    if (session->tty == NULL || size == 0)
        return 0;
    typing = true;
    ssize_t taken = tty_input(session->tty, data, size, false);
    typing = false;
    return taken < 0 ? 0 : (size_t) taken;
}

void kl_session_resize(kl_session *session, int columns, int rows) {
    if (session->tty == NULL || columns <= 0 || rows <= 0)
        return;
    lock(&session->tty->lock);
    tty_set_winsize(session->tty, (struct winsize_) {.col = columns, .row = rows});
    unlock(&session->tty->lock);
}

void kl_session_close(kl_session *session) {
    pthread_mutex_lock(&sessions_lock);
    for (struct kl_session **slot = &sessions; *slot != NULL; slot = &(*slot)->next) {
        if (*slot == session) {
            *slot = session->next;
            break;
        }
    }
    pthread_mutex_unlock(&sessions_lock);

    pthread_mutex_lock(&session->lock);
    session->closed = true;
    session->ready = NULL;
    session->exited = NULL;
    bool ended = session->ended;
    pthread_cond_broadcast(&session->drained);
    pthread_mutex_unlock(&session->lock);

    struct tty *tty = session->tty;
    if (tty != NULL) {
        lock(&tty->lock);
        pid_t_ foreground = tty->fg_group;
        tty_hangup(tty);
        unlock(&tty->lock);
        if (!ended) {
            if (foreground > 0 && foreground != session->pid)
                send_group_signal(foreground, SIGHUP_, SIGINFO_NIL);
            if (session->pid > 0)
                send_group_signal(session->pid, SIGHUP_, SIGINFO_NIL);
        }
        lock(&ttys_lock);
        tty_release(tty);
        unlock(&ttys_lock);
    }
    session_release(session);
}

// MARK: - Files

struct write_request {
    const char *path;
    const void *data;
    size_t size;
    int mode;
};

static int write_file(void *data) {
    struct write_request *request = data;
    current = pid_get_task(1);
    if (current == NULL)
        return _ESRCH;
    struct fd *fd = generic_open(request->path, O_WRONLY_ | O_CREAT_ | O_TRUNC_, request->mode);
    if (IS_ERR(fd))
        return (int) PTR_ERR(fd);
    const char *bytes = request->data;
    size_t left = request->size;
    int err = 0;
    while (left > 0) {
        ssize_t wrote = fd->ops->write(fd, bytes, left);
        if (wrote <= 0) {
            err = wrote < 0 ? (int) wrote : _EIO;
            break;
        }
        bytes += wrote;
        left -= wrote;
    }
    fd_close(fd);
    if (err == 0)
        err = generic_setattrat(AT_PWD, request->path, (struct attr) {.type = attr_mode, .mode = request->mode}, true);
    return err;
}

int kl_write_file(const char *path, const void *data, size_t size, int mode) {
    if (!kl_is_running())
        return _ENODEV;
    struct write_request request = {path, data, size, mode};
    return run_job(write_file, &request);
}

void kl_refresh_dns(void) {
    char text[1024];
    kl_dns_config(text, sizeof(text));
    kl_write_file("/etc/resolv.conf", text, strlen(text), 0644);
}

// MARK: - Boot

struct boot_request {
    const char *folder;
    const char *share;
};

static int boot(void *data) {
    struct boot_request *request = data;
    char root[MAX_PATH + 1];
    if (snprintf(root, sizeof(root), "%s/data", request->folder) >= (int) sizeof(root))
        return _ENAMETOOLONG;
    int err = mount_root(&fakefs, root);
    if (err < 0)
        return err;
    err = become_first_process();
    if (err < 0)
        return err;

    tty_drivers[TTY_CONSOLE_MAJOR] = &console_driver;
    set_console_device(TTY_CONSOLE_MAJOR, 1);
    generic_mkdirat(AT_PWD, "/dev", 0755);
    generic_mkdirat(AT_PWD, "/proc", 0555);
    create_some_device_nodes();
    err = dyn_dev_register(&request_dev, DEV_CHAR, DYN_DEV_MAJOR, DEV_KESTREL_MINOR);
    if (err == 0)
        generic_mknodat(AT_PWD, "/dev/kestrel", S_IFCHR | 0666, dev_make(DYN_DEV_MAJOR, DEV_KESTREL_MINOR));
    kl_register_devices();

    do_mount(&procfs, "proc", "/proc", "", 0);
    do_mount(&devptsfs, "devpts", "/dev/pts", "", 0);
    if (request->share != NULL) {
        generic_mkdirat(AT_PWD, "/mnt", 0755);
        generic_mkdirat(AT_PWD, "/mnt/kestrel", 0755);
        do_mount(&realfs, request->share, "/mnt/kestrel", "", 0);
    }

    // init only collects ended processes; nobody types into it.
    struct fd *null = generic_open("/dev/null", O_RDWR_, 0);
    if (!IS_ERR(null)) {
        null->refcount = 0;
        for (int i = 0; i < 3; i++)
            current->files->files[i] = fd_retain(null);
    }
    exit_hook = process_exited;
    err = do_execve("/sbin/init", 1, "/sbin/init\0", "TERM=dumb\0PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin\0");
    if (err < 0)
        return err;
    task_start(current);
    return 0;
}

int kl_boot(const char *folder, const char *share, const char *socket_prefix, const char *hostname) {
    pthread_mutex_lock(&state_lock);
    if (booted) {
        int result = halted ? _ESHUTDOWN : 0;
        pthread_mutex_unlock(&state_lock);
        return result;
    }
    if (socket_prefix != NULL)
        sock_tmp_prefix = strdup(socket_prefix);
    if (hostname != NULL)
        uname_hostname_override = strdup(hostname);
    proc_ish_version = "Kestrel OS (iSH " KL_ENGINE_VERSION ")";
    uname_version = "Kestrel OS";
    struct boot_request request = {folder, share};
    int err = run_job(boot, &request);
    if (err == 0)
        booted = true;
    pthread_mutex_unlock(&state_lock);
    if (err == 0)
        kl_refresh_dns();
    return err;
}
