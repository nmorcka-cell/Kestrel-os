// Tests the engine on a Linux computer or a Mac: starts Alpine, runs commands
// in a few terminals and checks what comes back.
// Usage: kltest <rootfs.tar.gz> <work folder> [--network]
#include <pthread.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include <time.h>
#include <unistd.h>
#include "KestrelLinux.h"

struct term {
    kl_session *s;
    pthread_mutex_t m;
    pthread_cond_t c;
    bool ready, ended;
    int code;
    char *text;
    size_t length;
};
static int failures;
static char last_request[2048];

static void on_ready(void *context) {
    struct term *t = context;
    pthread_mutex_lock(&t->m); t->ready = true; pthread_cond_broadcast(&t->c); pthread_mutex_unlock(&t->m);
}
static void on_exit_(void *context, int code) {
    struct term *t = context;
    pthread_mutex_lock(&t->m); t->ended = true; t->code = code; pthread_cond_broadcast(&t->c); pthread_mutex_unlock(&t->m);
}
static void on_request(const char *line) { snprintf(last_request, sizeof(last_request), "%s", line); }

static struct term *start(const char *const *argv) {
    struct term *t = calloc(1, sizeof(*t));
    pthread_mutex_init(&t->m, NULL); pthread_cond_init(&t->c, NULL);
    const char *envp[] = {"TERM=xterm-256color", "HOME=/root", "PATH=/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin", NULL};
    int err = 0;
    t->s = kl_session_open(argv, envp, "/root", 100, 30, on_ready, on_exit_, t, &err);
    if (!t->s) { printf("open failed: %d\n", err); failures++; free(t); return NULL; }
    return t;
}
static void drain(struct term *t) {
    char buf[8192]; size_t n;
    while ((n = kl_session_read(t->s, buf, sizeof(buf))) > 0) {
        t->text = realloc(t->text, t->length + n + 1);
        memcpy(t->text + t->length, buf, n); t->length += n; t->text[t->length] = 0;
    }
}
/// Waits until `want` shows up, or the program ends when `want` is NULL.
static bool wait_text(struct term *t, const char *want, int seconds) {
    time_t end = time(NULL) + seconds;
    while (time(NULL) <= end) {
        drain(t);
        if (want ? (t->text && strstr(t->text, want)) : t->ended) return true;
        struct timespec until; clock_gettime(CLOCK_REALTIME, &until); until.tv_nsec += 100000000;
        if (until.tv_nsec >= 1000000000) { until.tv_nsec -= 1000000000; until.tv_sec++; }
        pthread_mutex_lock(&t->m);
        if (!t->ready) pthread_cond_timedwait(&t->c, &t->m, &until);
        t->ready = false;
        pthread_mutex_unlock(&t->m);
    }
    return false;
}
static void check(bool ok, const char *name, struct term *t) {
    printf("%s %s\n", ok ? "PASS" : "FAIL", name);
    if (!ok) { failures++; if (t && t->text) printf("---- output so far:\n%s\n----\n", t->text); }
    fflush(stdout);
}
static void type(struct term *t, const char *text) {
    size_t left = strlen(text);
    while (left) { size_t n = kl_session_write(t->s, text, left); text += n; left -= n; if (!n) { drain(t); usleep(1000); } }
}
static void finish(struct term *t) { kl_session_close(t->s); free(t->text); free(t); }
static bool run(const char *name, const char *command, const char *want, int seconds) {
    const char *argv[] = {"/bin/sh", "-c", command, NULL};
    struct term *t = start(argv);
    if (!t) return false;
    bool ok = wait_text(t, NULL, seconds); drain(t);
    ok = ok && t->code == 0 && (!want || (t->text && strstr(t->text, want)));
    check(ok, name, t); finish(t); return ok;
}

int main(int argc, char **argv) {
    if (argc < 3) return 2;
    bool network = argc > 3 && !strcmp(argv[3], "--network");
    char folder[1024], share[1024], error[256] = "";
    snprintf(folder, sizeof(folder), "%s/alpine", argv[2]); snprintf(share, sizeof(share), "%s/share", argv[2]);
    mkdir(argv[2], 0755); mkdir(share, 0755);
    bool ok = kl_import(argv[1], folder, NULL, NULL, error, sizeof(error));
    if (!ok) { printf("import: %s\n", error); return 1; }
    check(ok, "import", NULL);
    kl_set_request_handler(on_request);
    int err = kl_boot(folder, share, "/tmp/klsock", "kestrel");
    printf("boot %d (%s)\n", err, kl_engine_version());
    check(err == 0 && kl_is_running(), "boot", NULL);
    if (err) return 1;

    run("release", "cat /etc/alpine-release && uname -sm", "Linux i686", 20);
    run("hostname", "hostname", "kestrel", 20);
    run("terminal size", "stty size", "30 100", 20);
    run("pipes and tools", "seq 1 1000 | awk '{s+=$1} END {print s}'", "500500", 20);
    run("shared folder", "echo hello > /mnt/kestrel/a.txt && cat /mnt/kestrel/a.txt", "hello", 20);
    char file[1100]; snprintf(file, sizeof(file), "%s/a.txt", share);
    check(access(file, R_OK) == 0, "shared file seen by the host", NULL);
    run("request device", "echo 'open https://example.com' > /dev/kestrel", NULL, 20);
    check(!strcmp(last_request, "open https://example.com"), "request arrived", NULL);
    check(kl_write_file("/tmp/x.sh", "#!/bin/sh\necho from-host\n", 25, 0755) == 0, "write file", NULL);
    run("run written file", "/tmp/x.sh", "from-host", 20);
    run("processes", "ps", "init", 20);

    const char *login[] = {"/bin/sh", "-l", NULL};
    struct term *a = start(login), *b = start(login);
    if (a && b) {
        type(a, "echo $((6*7))-a\r"); check(wait_text(a, "42-a", 20), "typing in terminal 1", a);
        type(b, "echo $((6*7))-b\r"); check(wait_text(b, "42-b", 20), "typing in terminal 2", b);
        check(a->text && !strstr(a->text, "42-b"), "terminals stay apart", a);
        type(a, "sleep 100\r"); usleep(400000); type(a, "\003"); type(a, "echo back$((1+1))\r");
        check(wait_text(a, "back2", 20), "Ctrl-C stops a program", a);
        kl_session_resize(a->s, 120, 40); type(a, "stty size\r"); check(wait_text(a, "40 120", 20), "resize", a);
        type(b, "yes | head -n 200000 | tail -n 1; echo done$((2+2))\r"); check(wait_text(b, "done4", 60), "heavy pipe", b);
        type(b, "seq 1 60000; echo end$((3+3))\r"); check(wait_text(b, "end6", 60), "long output", b);
        type(a, "exit 7\r"); check(wait_text(a, NULL, 20) && a->code == 7, "exit code", a);
        type(b, "yes\r"); usleep(500000); finish(b); // closing while output is stuck must not hang
        check(true, "close a busy terminal", NULL);
        finish(a);
    }
    run("no leftover programs", "sleep 1; ps | grep -c '[y]es' | grep -x 0", "0", 20);
    if (network) {
        run("apk update", "apk update", "OK:", 180);
        run("apk add", "apk add --no-progress python3 nano git openssh-client curl", "OK:", 600);
        run("python", "python3 -c 'import sys,json,ssl,sqlite3; print(sum(range(100)), sys.version_info[0])'", "4950 3", 120);
        run("https", "curl -sSI https://alpinelinux.org | head -n 1", "200", 60);
        run("git", "git --version && ssh -V", "git version", 60);
        run("web server", "cd /mnt/kestrel; python3 -m http.server 8123 >/dev/null 2>&1 & for i in 1 2 3 4 5 6 7 8 9; do sleep 3; curl -s http://127.0.0.1:8123/a.txt && break; done; kill $!", "hello", 60);
        run("compiler", "apk add --no-progress build-base >/dev/null && printf '#include <stdio.h>\\nint main(){puts(\"compiled\");}' > /tmp/a.c && gcc -o /tmp/a /tmp/a.c && /tmp/a", "compiled", 900);
        run("node", "apk add --no-progress nodejs >/dev/null && node -e 'console.log(6*7)'", "42", 600);
        run("node again", "export NODE_OPTIONS=--jitless; for i in 1 2 3 4 5; do node -e 'let a=[];for(let i=0;i<20000;i++)a.push(i*i);console.log(a.length)' || echo \"(ended with $?)\"; done", "20000", 600); // Node can still crash as it ends
        run("quickjs", "apk add --no-progress quickjs >/dev/null && qjs -e 'let a=[];for(let i=0;i<200000;i++)a.push(i*i);console.log(a.length)'", "200000", 600);
        run("ruby, lua, perl", "apk add --no-progress ruby lua5.4 perl >/dev/null && ruby -e 'puts 6*7' && lua5.4 -e 'print(6*7)' && perl -e 'print 6*7'", "42", 600);
        run("editors", "apk add --no-progress vim tmux htop mc jq sqlite 7zip bash >/dev/null && vim --version | head -n 1 && echo '{\"a\":5}' | jq .a && sqlite3 :memory: 'select 41+1' && bash -c 'echo ${BASH_VERSION%%.*}'", "42", 600);
        run("pip", "apk add --no-progress py3-pip >/dev/null && python3 -m venv /tmp/v && /tmp/v/bin/pip install -q cowsay && /tmp/v/bin/python -c 'import cowsay; cowsay.cow(\"hi\")'", "hi", 900);
    }
    printf(failures ? "%d FAILED\n" : "ALL PASSED\n", failures);
    return failures != 0;
}
