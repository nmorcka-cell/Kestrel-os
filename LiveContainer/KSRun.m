//
//  KSRun.m
//  Kestrel OS
//
//  The record is one fixed block of memory backed by a file. The kernel keeps
//  what was written to it even when the process is killed, and a signal
//  handler can write to it without calling anything that isn't safe there.
//

#import "KSRun.h"

#include <dlfcn.h>
#include <fcntl.h>
#include <math.h>
#include <os/proc.h>
#include <stdatomic.h>
#include <string.h>
#include <sys/mman.h>
#include <sys/stat.h>
#include <sys/sysctl.h>
#include <sys/ucontext.h>
#include <time.h>
#include <unistd.h>

extern int csops(pid_t pid, unsigned int ops, void *useraddr, size_t usersize);
#ifndef CS_DEBUGGED
#define CS_DEBUGGED 0x10000000
#endif

enum { KSPhaseStarting = 1, KSPhaseOnScreen = 2, KSPhaseAside = 3, KSPhaseLeaving = 4, KSPhaseQuit = 5 };
enum { KSKindKestrel = 1, KSKindApp = 2, KSKindSigner = 3 };

typedef struct {
    uint32_t magic;
    uint32_t version;
    volatile uint32_t phase;
    uint32_t kind;
    volatile int32_t signal;
    volatile int32_t signalCode;
    volatile uint64_t address;
    volatile uint64_t imageOffset;
    double startedAt;
    volatile double phaseAt;
    volatile double signalAt;
    double bootedAt;
    volatile double memoryWarningAt;
    volatile uint64_t memoryLeft;
    volatile uint32_t jit;
    char app[256];
    char doing[256];
    char image[256];
    char exceptionName[128];
    char exceptionReason[1024];
} KSRunRecord;

static const uint32_t KSMagic = 0x4B53524E;
static const uint32_t KSVersion = 1;

static KSRunRecord *KSRecord = NULL;
static atomic_flag KSSignalSeen = ATOMIC_FLAG_INIT;

static double KSNow(void) {
    return [NSDate date].timeIntervalSince1970;
}

static NSString *KSLibraryPath(NSString *name) {
    const char *home = getenv("LC_HOME_PATH") ?: getenv("HOME");
    return home ? [NSString stringWithFormat:@"%s/Library/%@", home, name] : nil;
}

static double KSBootTime(void) {
    struct timeval boot = {0};
    size_t size = sizeof(boot);
    int name[2] = {CTL_KERN, KERN_BOOTTIME};
    return sysctl(name, 2, &boot, &size, NULL, 0) == 0 ? (double)boot.tv_sec : 0;
}

static BOOL KSHasJIT(void) {
    int flags = 0;
    csops(getpid(), 0, &flags, sizeof(flags));
    return (flags & CS_DEBUGGED) != 0;
}

static void KSCopy(char *target, size_t size, NSString *text) {
    // strlcpy can cut a character in half, which the reader puts up with.
    strlcpy(target, text.UTF8String ?: "", size);
}

static NSString *KSText(const char *bytes, size_t size) {
    size_t length = strnlen(bytes, size);
    while (length > 0) {
        NSString *text = [[NSString alloc] initWithBytes:bytes length:length encoding:NSUTF8StringEncoding];
        if (text) return text;
        length--;
    }
    return @"";
}

static void KSSetPhase(uint32_t phase) {
    if (!KSRecord) return;
    // Opening an app asks iPadOS to open Kestrel OS again, which can bring this
    // process to the front once more just before it ends.
    if (KSRecord->phase == KSPhaseLeaving && phase != KSPhaseQuit && KSNow() - KSRecord->phaseAt < 10) return;
    KSRecord->phase = phase;
    KSRecord->phaseAt = KSNow();
}

// MARK: - The last run

static NSDictionary *KSDictionary(const KSRunRecord *record) {
    static NSString *const kinds[] = {@"", @"kestrel", @"app", @"signer"};
    static NSString *const phases[] = {@"", @"starting", @"onScreen", @"aside", @"leaving", @"quit"};
    return @{
        @"kind": record->kind <= KSKindSigner ? kinds[record->kind] : @"",
        @"phase": record->phase <= KSPhaseQuit ? phases[record->phase] : @"",
        @"signal": @(record->signal),
        @"signalCode": @(record->signalCode),
        @"address": @(record->address),
        @"image": KSText(record->image, sizeof(record->image)),
        @"imageOffset": @(record->imageOffset),
        @"started": @(record->startedAt),
        @"phaseAt": @(record->phaseAt),
        @"signalAt": @(record->signalAt),
        @"memoryWarning": @(record->memoryWarningAt),
        @"memoryLeft": @(record->memoryLeft),
        @"jit": @(record->jit != 0),
        @"app": KSText(record->app, sizeof(record->app)),
        @"doing": KSText(record->doing, sizeof(record->doing)),
        @"exception": KSText(record->exceptionName, sizeof(record->exceptionName)),
        @"reason": KSText(record->exceptionReason, sizeof(record->exceptionReason)),
    };
}

/// Whether the run ended in a way worth telling: it crashed, or it ended while
/// it was on screen. An app put aside first was closed by the person or by
/// iPadOS, which is normal.
static BOOL KSEndedOddly(const KSRunRecord *record) {
    if (record->signal != 0 || record->exceptionName[0]) return YES;
    // The iPad restarted, or Kestrel OS was replaced by an update meanwhile.
    if (fabs(record->bootedAt - KSBootTime()) > 60) return NO;
    struct stat info;
    if (stat(NSBundle.mainBundle.executablePath.fileSystemRepresentation ?: "", &info) == 0
        && (double)info.st_ctimespec.tv_sec >= record->startedAt) return NO;
    return record->phase == KSPhaseStarting || record->phase == KSPhaseOnScreen
        || (record->phase == KSPhaseQuit && record->kind == KSKindApp);
}

static void KSKeepLastRun(const KSRunRecord *record) {
    if (record->magic != KSMagic || record->version != KSVersion || record->startedAt <= 0) return;
    NSDictionary *run = KSDictionary(record);
    if (record->kind == KSKindApp) {
        [run writeToFile:KSLibraryPath(@"KestrelLastApp.plist") atomically:YES];
    }
    if (!KSEndedOddly(record)) return;
    NSString *path = KSLibraryPath(@"KestrelEndedRuns.plist");
    NSMutableArray *runs = [NSMutableArray arrayWithContentsOfFile:path] ?: [NSMutableArray array];
    [runs addObject:run];
    while (runs.count > 20) [runs removeObjectAtIndex:0];
    [runs writeToFile:path atomically:YES];
}

// MARK: - Crashes

void KSRunRecordSignal(int number, siginfo_t *info, void *context) {
    if (!KSRecord || atomic_flag_test_and_set(&KSSignalSeen)) return;
    KSRecord->signal = number;
    KSRecord->signalAt = (double)time(NULL);
    KSRecord->signalCode = info ? info->si_code : 0;
    KSRecord->address = info ? (uint64_t)info->si_addr : 0;
#if defined(__arm64__)
    if (!context) return;
    ucontext_t *state = (ucontext_t *)context;
    if (!state->uc_mcontext) return;
    uint64_t places[2] = {
        (uint64_t)__darwin_arm_thread_state64_get_pc(state->uc_mcontext->__ss),
        (uint64_t)__darwin_arm_thread_state64_get_lr(state->uc_mcontext->__ss),
    };
    // Everything that matters is written. Finding the library's name takes a
    // lock that the crashed thread may hold, so an alarm ends the wait.
    signal(SIGALRM, SIG_DFL);
    alarm(2);
    for (int i = 0; i < 2; i++) {
        Dl_info library;
        if (places[i] == 0 || dladdr((const void *)places[i], &library) == 0 || !library.dli_fname) continue;
        const char *name = strrchr(library.dli_fname, '/');
        strlcpy(KSRecord->image, name ? name + 1 : library.dli_fname, sizeof(KSRecord->image));
        KSRecord->imageOffset = places[i] - (uint64_t)library.dli_fbase;
        break;
    }
    alarm(0);
#endif
}

static void KSSignalHandler(int number, siginfo_t *info, void *context) {
    KSRunRecordSignal(number, info, context);
    struct sigaction usual;
    memset(&usual, 0, sizeof(usual));
    usual.sa_handler = SIG_DFL;
    sigaction(number, &usual, NULL);
    // A fault happens again when this returns, and then ends the process with
    // the right crash report. A signal that was sent has to be sent again.
    if (number == SIGABRT || !info || info->si_code == 0 || info->si_code >= SI_USER) raise(number);
}

void KSRunRecordException(NSException *exception) {
    if (!KSRecord) return;
    KSCopy(KSRecord->exceptionName, sizeof(KSRecord->exceptionName), exception.name);
    KSCopy(KSRecord->exceptionReason, sizeof(KSRecord->exceptionReason), exception.reason);
}

static void KSInstallCrashHandlers(void) {
    // Apps that set their own handlers later replace these, as they would have
    // replaced the system's.
    const int signals[] = {SIGSEGV, SIGBUS, SIGABRT, SIGILL, SIGFPE, SIGTRAP, SIGSYS};
    for (size_t i = 0; i < sizeof(signals) / sizeof(signals[0]); i++) {
        struct sigaction action;
        memset(&action, 0, sizeof(action));
        action.sa_sigaction = KSSignalHandler;
        action.sa_flags = SA_SIGINFO | SA_ONSTACK;
        sigemptyset(&action.sa_mask);
        sigaction(signals[i], &action, NULL);
    }
}

static void KSQuit(void) {
    KSSetPhase(KSPhaseQuit);
}

// MARK: - This run

static void KSWatch(void) {
    // Names as text: this framework must not link UIKit.
    NSNotificationCenter *center = NSNotificationCenter.defaultCenter;
    [center addObserverForName:@"UISceneDidActivateNotification" object:nil queue:nil usingBlock:^(__unused NSNotification *note) {
        KSSetPhase(KSPhaseOnScreen);
        KSRecord->jit = KSHasJIT();
    }];
    for (NSString *name in @[@"UISceneWillDeactivateNotification", @"UISceneDidEnterBackgroundNotification"]) {
        [center addObserverForName:name object:nil queue:nil usingBlock:^(__unused NSNotification *note) {
            KSSetPhase(KSPhaseAside);
        }];
    }
    [center addObserverForName:@"UIApplicationWillTerminateNotification" object:nil queue:nil usingBlock:^(__unused NSNotification *note) {
        KSSetPhase(KSPhaseLeaving);
    }];
    static dispatch_source_t memory;
    memory = dispatch_source_create(DISPATCH_SOURCE_TYPE_MEMORYPRESSURE, 0,
                                    DISPATCH_MEMORYPRESSURE_WARN | DISPATCH_MEMORYPRESSURE_CRITICAL,
                                    dispatch_get_global_queue(QOS_CLASS_UTILITY, 0));
    if (memory) {
        dispatch_source_set_event_handler(memory, ^{
            KSRecord->memoryLeft = os_proc_available_memory();
            KSRecord->memoryWarningAt = KSNow();
        });
        dispatch_resume(memory);
    }
}

void KSRunStartProcess(void) {
    if (KSRecord) return;
    @autoreleasepool {
        NSString *path = KSLibraryPath(@"KestrelRun.bin");
        int file = path ? open(path.fileSystemRepresentation, O_RDWR | O_CREAT, 0644) : -1;
        if (file < 0) return;
        KSRunRecord last;
        memset(&last, 0, sizeof(last));
        if (read(file, &last, sizeof(last)) == (ssize_t)sizeof(last)) KSKeepLastRun(&last);
        if (ftruncate(file, sizeof(KSRunRecord)) != 0) {
            close(file);
            return;
        }
        void *memory = mmap(NULL, sizeof(KSRunRecord), PROT_READ | PROT_WRITE, MAP_SHARED, file, 0);
        close(file);
        if (memory == MAP_FAILED) return;
        KSRunRecord *record = memory;
        memset(record, 0, sizeof(*record));
        record->magic = KSMagic;
        record->version = KSVersion;
        record->kind = KSKindKestrel;
        record->bootedAt = KSBootTime();
        record->startedAt = KSNow();
        record->phaseAt = record->startedAt;
        record->phase = KSPhaseStarting;
        KSRecord = record;
        KSInstallCrashHandlers();
        KSWatch();
        atexit(KSQuit);
    }
}

void KSRunBeginApp(NSString *folder, BOOL isSigner) {
    if (!KSRecord) return;
    KSCopy(KSRecord->app, sizeof(KSRecord->app), folder);
    KSRecord->kind = isSigner ? KSKindSigner : KSKindApp;
    KSRecord->jit = KSHasJIT();
}

void KSRunLeaving(void) {
    KSSetPhase(KSPhaseLeaving);
}

@implementation KSRun

+ (NSArray *)takeEndedRuns {
    NSString *path = KSLibraryPath(@"KestrelEndedRuns.plist");
    NSArray *runs = path ? [NSArray arrayWithContentsOfFile:path] : nil;
    if (runs) [NSFileManager.defaultManager removeItemAtPath:path error:nil];
    return runs ?: @[];
}

+ (NSDictionary *)lastApp {
    NSString *path = KSLibraryPath(@"KestrelLastApp.plist");
    return path ? [NSDictionary dictionaryWithContentsOfFile:path] : nil;
}

+ (void)noteDoing:(NSString *)text {
    if (KSRecord) KSCopy(KSRecord->doing, sizeof(KSRecord->doing), text);
}

+ (void)reportProblem:(NSDictionary *)problem {
    NSString *folder = KSLibraryPath(@"KestrelProblems");
    if (!folder || ![NSPropertyListSerialization propertyList:problem isValidForFormat:NSPropertyListBinaryFormat_v1_0]) return;
    NSFileManager *files = NSFileManager.defaultManager;
    [files createDirectoryAtPath:folder withIntermediateDirectories:YES attributes:nil error:nil];
    // A part that fails over and over must not fill the iPad.
    if ([files contentsOfDirectoryAtPath:folder error:nil].count >= 50) return;
    NSMutableDictionary *kept = [problem mutableCopy];
    kept[@"time"] = @(KSNow());
    NSString *name = [NSString stringWithFormat:@"%.3f-%@.plist", KSNow(), [NSUUID UUID].UUIDString];
    [kept writeToFile:[folder stringByAppendingPathComponent:name] atomically:YES];
}

+ (NSArray *)takeReportedProblems {
    NSString *folder = KSLibraryPath(@"KestrelProblems");
    if (!folder) return @[];
    NSFileManager *files = NSFileManager.defaultManager;
    NSMutableArray *problems = [NSMutableArray array];
    for (NSString *name in [[files contentsOfDirectoryAtPath:folder error:nil] sortedArrayUsingSelector:@selector(compare:)]) {
        NSString *path = [folder stringByAppendingPathComponent:name];
        NSDictionary *problem = [NSDictionary dictionaryWithContentsOfFile:path];
        if (problem) [problems addObject:problem];
        [files removeItemAtPath:path error:nil];
    }
    return problems;
}

@end
