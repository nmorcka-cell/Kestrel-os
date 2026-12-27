/* SPDX-License-Identifier: GPL-3.0-or-later
 * Casement's first program: a small real Windows program, to see that the
 * engine works before trying anything large. It prints to the terminal, writes
 * a file, and opens a window with a button. With /quiet it opens no window. */
#include <windows.h>
#include <stdio.h>
#include <string.h>

static int presses;
static HFONT font;

static const char *kind(void) { return sizeof(void *) == 8 ? "64-bit" : "32-bit"; }

static LRESULT CALLBACK handler(HWND w, UINT m, WPARAM wp, LPARAM lp)
{
    switch (m) {
    case WM_CREATE:
        CreateWindowA("BUTTON", "Press me", WS_CHILD | WS_VISIBLE, 40, 130, 160, 44, w, (HMENU)1, NULL, NULL);
        return 0;
    case WM_COMMAND:
        if (LOWORD(wp) == 1) { presses++; InvalidateRect(w, NULL, TRUE); }
        return 0;
    case WM_PAINT: {
        PAINTSTRUCT ps;
        HDC dc = BeginPaint(w, &ps);
        char line[120];
        HGDIOBJ old = SelectObject(dc, font);
        SetBkMode(dc, TRANSPARENT);
        snprintf(line, sizeof line, "A real %s Windows program is running.", kind());
        TextOutA(dc, 40, 34, line, (int)strlen(line));
        snprintf(line, sizeof line, "Button pressed %d times.", presses);
        TextOutA(dc, 40, 74, line, (int)strlen(line));
        SelectObject(dc, old);
        EndPaint(w, &ps);
        return 0;
    }
    case WM_DESTROY:
        PostQuitMessage(0);
        return 0;
    }
    return DefWindowProcA(w, m, wp, lp);
}

int main(int argc, char **argv)
{
    WNDCLASSA c = {0};
    MSG msg;
    FILE *f;

    printf("Hello from a real %s Windows program.\n", kind());
    fflush(stdout);
    f = fopen("first-ran.txt", "w");
    if (f) { fprintf(f, "It ran.\n"); fclose(f); printf("It wrote first-ran.txt next to itself.\n"); }
    else printf("It could not write a file here.\n");
    fflush(stdout);
    if (argc > 1 && !strcmp(argv[1], "/quiet")) return f ? 0 : 1;

    font = CreateFontA(-20, 0, 0, 0, FW_NORMAL, 0, 0, 0, DEFAULT_CHARSET, 0, 0, 0, 0, "Segoe UI");
    c.lpfnWndProc = handler;
    c.hInstance = GetModuleHandleA(NULL);
    c.hbrBackground = (HBRUSH)(COLOR_WINDOW + 1);
    c.hCursor = LoadCursorA(NULL, (LPCSTR)IDC_ARROW);
    c.lpszClassName = "CasementFirst";
    RegisterClassA(&c);
    if (!CreateWindowA(c.lpszClassName, "First program", WS_OVERLAPPEDWINDOW | WS_VISIBLE, CW_USEDEFAULT, CW_USEDEFAULT, 480, 260, NULL, NULL, c.hInstance, NULL)) {
        printf("It could not open a window (error %lu).\n", GetLastError());
        return 2;
    }
    while (GetMessageA(&msg, NULL, 0, 0) > 0) { TranslateMessage(&msg); DispatchMessageA(&msg); }
    return 0;
}
