//
//  KestrelGuestTerminal.m
//  Kestrel OS
//
//  Terminal apps from other places, like the ones made for jailbroken
//  iPads, ask the system for a terminal (openpty, forkpty) and start a shell
//  in it (posix_spawn). iPadOS refuses both to every normal app. When it does,
//  this gives the app a shell in Kestrel OS's own Linux instead: the same
//  Alpine Linux that the Terminal app uses. It can't give an app programs or
//  files of iPadOS itself, and it does nothing in apps that never ask.
//
#import <Foundation/Foundation.h>
#include <TargetConditionals.h>
#include <dlfcn.h>
#include <errno.h>
#include <pthread.h>
#include <signal.h>
#include <spawn.h>
#include <stdarg.h>
#include <sys/ioctl.h>
#include <sys/socket.h>
#include <sys/wait.h>
#include <termios.h>
#include <unistd.h>
#include <util.h>
#import "../LiveContainer/utils.h"
#include "../Linux/KestrelLinux.h"

#pragma mark - The Linux engine

static struct {
    __typeof__(&kl_import) import;
    __typeof__(&kl_boot) boot;
    __typeof__(&kl_is_running) isRunning;
    __typeof__(&kl_write_file) writeFile;
    __typeof__(&kl_session_open) open;
    __typeof__(&kl_session_read) read;
    __typeof__(&kl_session_write) write;
    __typeof__(&kl_session_resize) resize;
    __typeof__(&kl_session_close) close;
} engine;

static NSString *frameworkPath(void) {
    NSString *bundle = NSUserDefaults.lcMainBundle.bundlePath;
    if (NSUserDefaults.isLiveProcess) {
        bundle = bundle.stringByDeletingLastPathComponent.stringByDeletingLastPathComponent;
    }
    return [bundle stringByAppendingPathComponent:@"Frameworks/KestrelLinux.framework"];
}

/// Opens the engine and starts Linux, once. Returns what went wrong, or nil.
static NSString *startLinux(void (^say)(NSString *)) {
    static pthread_mutex_t lock = PTHREAD_MUTEX_INITIALIZER;
    pthread_mutex_lock(&lock);
    @try {
        if (!engine.open) {
            void *handle = dlopen([frameworkPath() stringByAppendingPathComponent:@"KestrelLinux"].fileSystemRepresentation, RTLD_NOW | RTLD_LOCAL);
            if (!handle) return [NSString stringWithFormat:@"The Linux engine couldn't be opened. %s", dlerror() ?: ""];
            int (*version)(void) = dlsym(handle, "kl_api_version");
            if (!version || version() != KL_API_VERSION) return @"The Linux engine is a different version than Kestrel OS.";
            engine.import = dlsym(handle, "kl_import");
            engine.boot = dlsym(handle, "kl_boot");
            engine.isRunning = dlsym(handle, "kl_is_running");
            engine.writeFile = dlsym(handle, "kl_write_file");
            engine.read = dlsym(handle, "kl_session_read");
            engine.write = dlsym(handle, "kl_session_write");
            engine.resize = dlsym(handle, "kl_session_resize");
            engine.close = dlsym(handle, "kl_session_close");
            if (!engine.import || !engine.boot || !engine.isRunning || !engine.writeFile || !engine.read || !engine.write || !engine.resize || !engine.close) {
                return @"The Linux engine is missing a part.";
            }
            engine.open = dlsym(handle, "kl_session_open");
            if (!engine.open) return @"The Linux engine is missing a part.";
        }
        if (engine.isRunning()) return nil;

        // The same system as the Terminal app's, set up here if it never ran.
        NSFileManager *files = NSFileManager.defaultManager;
        const char *home = getenv("LC_HOME_PATH");
        if (!home) return @"Kestrel OS's folder wasn't found.";
        NSString *folder = [@(home) stringByAppendingPathComponent:@"Library/Application Support/Kestrel/Linux"];
        NSString *system = [folder stringByAppendingPathComponent:@"alpine"];
        BOOL isNew = ![files fileExistsAtPath:[system stringByAppendingPathComponent:@"meta.db"]];
        if (isNew) {
            say(@"Setting up Alpine Linux. This happens once.");
            NSError *error = nil;
            if (![files createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:&error]) return error.localizedDescription;
            NSString *fresh = [folder stringByAppendingPathComponent:@"new-app"];
            [files removeItemAtPath:fresh error:nil];
            char message[512] = "";
            if (!engine.import([frameworkPath() stringByAppendingPathComponent:@"alpine.tar.gz"].fileSystemRepresentation,
                               fresh.fileSystemRepresentation, NULL, NULL, message, sizeof message)) {
                return @(message);
            }
            [files removeItemAtPath:system error:nil];
            if (![files moveItemAtPath:fresh toPath:system error:&error]) return error.localizedDescription;
        }
        NSString *share = [@(home) stringByAppendingPathComponent:@"Documents/Kestrel/Files"];
        [files createDirectoryAtPath:share withIntermediateDirectories:YES attributes:nil error:nil];
        NSString *sockets = [NSTemporaryDirectory() stringByAppendingPathComponent:@"kl"];
        int code = engine.boot(system.fileSystemRepresentation, share.fileSystemRepresentation, sockets.fileSystemRepresentation, "kestrel");
        if (code != 0) return [NSString stringWithFormat:@"Linux couldn't start (error %d).", -code];
        if (isNew) {
            const char *inittab = "::sysinit:/bin/true\n";
            engine.writeFile("/etc/inittab", inittab, strlen(inittab), 0644);
        }
        return nil;
    } @finally {
        pthread_mutex_unlock(&lock);
    }
}

#pragma mark - Terminals

/// One terminal handed to the app: a pair of sockets, with Linux behind it.
@interface KGTerminal : NSObject {
@public
    int primary;            // the app's end
    int replica;            // the end the app would give its shell
    int inner;              // our copy of the replica
    BOOL started;
    struct winsize window;
    struct termios settings;
    kl_session *session;
    dispatch_queue_t output;
    dispatch_semaphore_t ended;
}
@end
@implementation KGTerminal
@end

static NSMutableArray<KGTerminal *> *terminals;     // under @synchronized

static int (*real_openpty)(int *, int *, char *, struct termios *, struct winsize *);
static pid_t (*real_forkpty)(int *, char *, struct termios *, struct winsize *);
static int (*real_posix_spawn)(pid_t *, const char *, const posix_spawn_file_actions_t *, const posix_spawnattr_t *, char *const[], char *const[]);
static int (*real_posix_spawnp)(pid_t *, const char *, const posix_spawn_file_actions_t *, const posix_spawnattr_t *, char *const[], char *const[]);
static int (*real_ioctl)(int, unsigned long, ...);
static int (*real_kill)(pid_t, int);
static pid_t (*real_waitpid)(pid_t, int *, int);
static int (*real_tcgetattr)(int, struct termios *);
static int (*real_tcsetattr)(int, int, const struct termios *);
static int (*real_isatty)(int);

/// The terminal an open file belongs to, or nil for every other file.
static KGTerminal *terminalFor(int file) {
    @synchronized (terminals) {
        for (KGTerminal *terminal in terminals) {
            if (terminal->primary == file || terminal->replica == file) return terminal;
        }
    }
    return nil;
}

static void sendAll(int file, const void *data, size_t size) {
    const char *from = data;
    while (size) {
        ssize_t sent = write(file, from, size);
        if (sent < 0 && errno == EINTR) continue;
        if (sent <= 0) return;
        from += sent;
        size -= (size_t)sent;
    }
}

static void say(KGTerminal *terminal, NSString *text) {
    NSData *line = [[text stringByAppendingString:@"\r\n"] dataUsingEncoding:NSUTF8StringEncoding];
    sendAll(terminal->inner, line.bytes, line.length);
}

static void pumpOutput(KGTerminal *terminal) {
    char buffer[16384];
    size_t size;
    while (terminal->session && (size = engine.read(terminal->session, buffer, sizeof buffer)) > 0) {
        sendAll(terminal->inner, buffer, size);
    }
}

static void outputReady(void *context) {
    KGTerminal *terminal = (__bridge KGTerminal *)context;
    dispatch_async(terminal->output, ^{ pumpOutput(terminal); });
}

static void shellEnded(void *context, int code) {
    KGTerminal *terminal = (__bridge KGTerminal *)context;
    dispatch_async(terminal->output, ^{
        pumpOutput(terminal);
        // The app reads the end of the file, as it would when a shell ends.
        shutdown(terminal->inner, SHUT_RDWR);
        dispatch_semaphore_signal(terminal->ended);
    });
}

/// Runs the shell for as long as the app keeps the terminal open.
static void *runTerminal(void *context) {
    @autoreleasepool {
        KGTerminal *terminal = (__bridge_transfer KGTerminal *)context;
        pthread_setname_np("Kestrel guest terminal");
        NSString *problem = startLinux(^(NSString *text) { say(terminal, text); });
        if (!problem) {
            const char *argv[] = { "/bin/sh", "-l", NULL };
            const char *envp[] = {
                "TERM=xterm-256color", "COLORTERM=truecolor", "HOME=/root", "USER=root", "LOGNAME=root", "SHELL=/bin/sh",
                "PATH=/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", "LANG=C.UTF-8", "KESTREL=1", NULL
            };
            int error = 0;
            int columns = terminal->window.ws_col ?: 80, rows = terminal->window.ws_row ?: 24;
            kl_session *session = engine.open(argv, envp, "/root", columns, rows, outputReady, shellEnded,
                                              (__bridge void *)terminal, &error);
            if (session) {
                dispatch_sync(terminal->output, ^{
                    terminal->session = session;
                    pumpOutput(terminal);
                });
                char buffer[4096];
                while (true) {
                    ssize_t size = read(terminal->inner, buffer, sizeof buffer);
                    if (size < 0 && errno == EINTR) continue;
                    if (size <= 0) break;       // the app closed it, or the shell ended
                    size_t done = 0;
                    while (done < (size_t)size) {
                        size_t taken = engine.write(session, buffer + done, (size_t)size - done);
                        done += taken;
                        if (!taken) {
                            // Full: the program isn't reading. Give up if it ended.
                            if (dispatch_semaphore_wait(terminal->ended, dispatch_time(DISPATCH_TIME_NOW, 20 * NSEC_PER_MSEC)) == 0) {
                                dispatch_semaphore_signal(terminal->ended);
                                break;
                            }
                        }
                    }
                }
                __block kl_session *closing = NULL;
                dispatch_sync(terminal->output, ^{
                    @synchronized (terminals) {
                        closing = terminal->session;
                        terminal->session = NULL;
                    }
                });
                engine.close(closing);
            } else {
                problem = [NSString stringWithFormat:@"The shell couldn't start (error %d).", -error];
            }
        }
        if (problem) say(terminal, [@"Kestrel OS: " stringByAppendingString:problem]);
        // Anything still on its way out goes first.
        dispatch_sync(terminal->output, ^{});
        @synchronized (terminals) { [terminals removeObjectIdenticalTo:terminal]; }
        shutdown(terminal->inner, SHUT_RDWR);
        close(terminal->inner);
    }
    return NULL;
}

static void startShell(KGTerminal *terminal) {
    terminal->started = YES;
    pthread_t thread;
    pthread_attr_t attributes;
    pthread_attr_init(&attributes);
    pthread_attr_setdetachstate(&attributes, PTHREAD_CREATE_DETACHED);
    pthread_attr_setstacksize(&attributes, 1 << 20);
    void *context = (__bridge_retained void *)terminal;
    if (pthread_create(&thread, &attributes, runTerminal, context) != 0) {
        KGTerminal *failed = (__bridge_transfer KGTerminal *)context;
        shutdown(failed->inner, SHUT_RDWR);
    }
    pthread_attr_destroy(&attributes);
}

static KGTerminal *makeTerminal(const struct termios *settings, const struct winsize *window) {
    int ends[2];
    if (socketpair(AF_UNIX, SOCK_STREAM, 0, ends) != 0) return nil;
    int inner = dup(ends[1]);
    if (inner < 0) {
        close(ends[0]);
        close(ends[1]);
        return nil;
    }
    int on = 1;
    setsockopt(ends[0], SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on);
    setsockopt(ends[1], SOL_SOCKET, SO_NOSIGPIPE, &on, sizeof on);
    KGTerminal *terminal = [KGTerminal new];
    terminal->primary = ends[0];
    terminal->replica = ends[1];
    terminal->inner = inner;
    if (window) terminal->window = *window;
    if (settings) terminal->settings = *settings;
    else {
        terminal->settings.c_iflag = BRKINT | ICRNL | IXON | IMAXBEL | IUTF8;
        terminal->settings.c_oflag = OPOST | ONLCR;
        terminal->settings.c_cflag = CREAD | CS8 | HUPCL;
        terminal->settings.c_lflag = ECHO | ECHOE | ECHOK | ICANON | ISIG | IEXTEN;
        cfsetspeed(&terminal->settings, B38400);
    }
    terminal->output = dispatch_queue_create("kestrel.guest.terminal", DISPATCH_QUEUE_SERIAL);
    terminal->ended = dispatch_semaphore_create(0);
    @synchronized (terminals) {
        // A closed terminal's numbers get used again.
        for (KGTerminal *old in terminals) {
            if (old->primary == ends[0] || old->primary == ends[1]) old->primary = -1;
            if (old->replica == ends[0] || old->replica == ends[1]) old->replica = -1;
        }
        [terminals addObject:terminal];
    }
    return terminal;
}

#pragma mark - What the app calls

static int new_openpty(int *primary, int *replica, char *name, struct termios *settings, struct winsize *window) {
    int result = real_openpty(primary, replica, name, settings, window);
    if (result == 0) return result;
    int why = errno;
    KGTerminal *terminal = makeTerminal(settings, window);
    if (!terminal) { errno = why; return result; }
    *primary = terminal->primary;
    *replica = terminal->replica;
    if (name) strcpy(name, "/dev/ttys000");
    return 0;
}

static pid_t new_forkpty(int *primary, char *name, struct termios *settings, struct winsize *window) {
    pid_t result = real_forkpty(primary, name, settings, window);
    if (result >= 0) return result;
    int why = errno;
    KGTerminal *terminal = makeTerminal(settings, window);
    if (!terminal) { errno = why; return result; }
    *primary = terminal->primary;
    if (name) strcpy(name, "/dev/ttys000");
    close(terminal->replica);
    terminal->replica = -1;
    startShell(terminal);
    // The app only learns its own number: a made-up one could belong to
    // another program, and one that doesn't exist looks like a shell that
    // has already ended.
    return getpid();
}

/// A terminal that was opened and has no shell yet.
static KGTerminal *waitingTerminal(void) {
    @synchronized (terminals) {
        for (KGTerminal *terminal in terminals.reverseObjectEnumerator) {
            if (!terminal->started) return terminal;
        }
    }
    return nil;
}

static int finishSpawn(int result, pid_t *pid) {
    if (result == 0) return 0;
    KGTerminal *terminal = waitingTerminal();
    if (!terminal) return result;
    startShell(terminal);
    if (pid) *pid = getpid();
    return 0;
}

static int new_posix_spawn(pid_t *pid, const char *path, const posix_spawn_file_actions_t *actions, const posix_spawnattr_t *attributes,
                           char *const argv[], char *const envp[]) {
    return finishSpawn(real_posix_spawn(pid, path, actions, attributes, argv, envp), pid);
}

static int new_posix_spawnp(pid_t *pid, const char *file, const posix_spawn_file_actions_t *actions, const posix_spawnattr_t *attributes,
                            char *const argv[], char *const envp[]) {
    return finishSpawn(real_posix_spawnp(pid, file, actions, attributes, argv, envp), pid);
}

static int new_ioctl(int file, unsigned long request, ...) {
    va_list list;
    va_start(list, request);
    void *argument = va_arg(list, void *);
    va_end(list);
    if (request == TIOCSWINSZ || request == TIOCGWINSZ || request == TIOCSCTTY) {
        KGTerminal *terminal = terminalFor(file);
        if (terminal) {
            if (request == TIOCGWINSZ) *(struct winsize *)argument = terminal->window;
            if (request == TIOCSWINSZ) {
                struct winsize window = *(struct winsize *)argument;
                @synchronized (terminals) {
                    terminal->window = window;
                    if (terminal->session && window.ws_col && window.ws_row) {
                        engine.resize(terminal->session, window.ws_col, window.ws_row);
                    }
                }
            }
            return 0;
        }
    }
    return real_ioctl(file, request, argument);
}

static BOOL hasShells(void) {
    @synchronized (terminals) {
        for (KGTerminal *terminal in terminals) if (terminal->started) return YES;
    }
    return NO;
}

/// The app means its shell, not itself: it goes away as the app closes the
/// terminal.
static int new_kill(pid_t pid, int signal) {
    if ((pid == getpid() || pid == -getpid()) && hasShells()) return 0;
    return real_kill(pid, signal);
}

static pid_t new_waitpid(pid_t pid, int *status, int options) {
    if (pid == getpid()) {
        if ((options & WNOHANG) && hasShells()) return 0;
        if (status) *status = 0;
        return pid;
    }
    return real_waitpid(pid, status, options);
}

static int new_tcgetattr(int file, struct termios *settings) {
    KGTerminal *terminal = terminalFor(file);
    if (!terminal) return real_tcgetattr(file, settings);
    *settings = terminal->settings;
    return 0;
}

static int new_tcsetattr(int file, int when, const struct termios *settings) {
    KGTerminal *terminal = terminalFor(file);
    if (!terminal) return real_tcsetattr(file, when, settings);
    terminal->settings = *settings;
    return 0;
}

static int new_isatty(int file) {
    return terminalFor(file) ? 1 : real_isatty(file);
}

__attribute__((constructor))
static void KestrelGuestTerminalInit(void) {
#if !TARGET_OS_SIMULATOR
    if (!NSUserDefaults.guestAppInfo) return;
    if ([NSUserDefaults.lcSharedDefaults boolForKey:@"KestrelGuestLinuxOff"]) return;
    if (![NSFileManager.defaultManager fileExistsAtPath:[frameworkPath() stringByAppendingPathComponent:@"KestrelLinux"]]) return;
    void (*rebind)(const void *, void *, void *, void *) = dlsym(RTLD_DEFAULT, "litehook_rebind_symbol");
    if (!rebind) return;
    terminals = [NSMutableArray new];
    // Looked up by name, so that these are the system's own functions and not
    // this library's way of calling them.
    #define HOOK(name) \
        real_##name = dlsym(RTLD_DEFAULT, #name); \
        if (real_##name) rebind(NULL, (void *)real_##name, (void *)new_##name, NULL);
    HOOK(openpty)
    HOOK(forkpty)
    HOOK(posix_spawn)
    HOOK(posix_spawnp)
    HOOK(ioctl)
    HOOK(kill)
    HOOK(waitpid)
    HOOK(tcgetattr)
    HOOK(tcsetattr)
    HOOK(isatty)
    #undef HOOK
#endif
}
