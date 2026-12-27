/* Stands in for two parts of Madeira that Casement leaves out: pairing on the
 * device (Kestrel OS does JIT itself) and Xbox sign-in. Each call says that it
 * is not available. */
#include <stdlib.h>
#include <string.h>
#include "MadeiraRPPairing.h"
#include "MadeiraXodus.h"

static void say(char **error) { if (error) *error = strdup("This part is not in Casement."); }

MadeiraRPPairing *madeira_rppairing_new(const char *name, char **error) { say(error); return NULL; }
uint16_t madeira_rppairing_port(const MadeiraRPPairing *s) { return 0; }
const char *madeira_rppairing_service_name(const MadeiraRPPairing *s) { return ""; }
size_t madeira_rppairing_txt_count(const MadeiraRPPairing *s) { return 0; }
const char *madeira_rppairing_txt_key(const MadeiraRPPairing *s, size_t i) { return ""; }
const char *madeira_rppairing_txt_value(const MadeiraRPPairing *s, size_t i) { return ""; }
int32_t madeira_rppairing_accept(const MadeiraRPPairing *s, MadeiraRPPairingPinCallback cb, void *ctx,
                                 uint8_t **plist, size_t *len, char **device, char **error) { say(error); return 1; }
void madeira_rppairing_cancel(const MadeiraRPPairing *s) {}
void madeira_rppairing_free(MadeiraRPPairing *s) {}
void madeira_rppairing_bytes_free(uint8_t *bytes, size_t len) { free(bytes); }
void madeira_rppairing_string_free(char *string) { free(string); }
int32_t madeira_rppairing_install_profile(const uint8_t *p, size_t pl, const char *host, uint16_t port,
                                          const uint8_t *profile, size_t len, uint32_t t, char **error) { say(error); return 3; }
int32_t madeira_rppairing_reopen_app(const uint8_t *p, size_t pl, const char *host, uint16_t port, const char *id, int32_t pid,
                                     MadeiraRPPairingReadyCallback ready, void *ctx, uint32_t *out, char **error) { say(error); return 3; }
int32_t madeira_apple_sign_in(const char *id, const char *pw, const char *server, const uint8_t *identity, size_t il,
                              const uint8_t *prov, size_t pl, MadeiraAppleTwoFactorCallback cb, void *ctx,
                              char **result, char **error) { say(error); return 3; }

int32_t madeira_xodus_init(const char *home, const char *run, char **error) { say(error); return 1; }
int32_t madeira_xodus_is_signed_in(void) { return 0; }
uint16_t madeira_xodus_tcp_port(void) { return 0; }
char *madeira_xodus_ipc_key(void) { return NULL; }
char *madeira_xodus_account_json(void) { return NULL; }
void madeira_xodus_sign_out(void) {}
char *madeira_xodus_login_url(const char *market) { return NULL; }
int32_t madeira_xodus_exchange_da_token(const char *j, int32_t f, char **url, char **error) { say(error); return -1; }
int32_t madeira_xodus_fetch_library(const char *market, char **json, char **error) { say(error); return 1; }
int32_t madeira_xodus_install_game(const char *id, const char *dest, const char *market, MadeiraXodusProgressCallback cb, void *ctx,
                                   const volatile int32_t *cancel, char **json, char **error) { say(error); return 1; }
int32_t madeira_xodus_prepare_launch(const char *dir, const char *market, char **error) { say(error); return -1; }
int32_t madeira_xodus_finish_launch(const char *dir, char **error) { return 0; }
void madeira_xodus_string_free(char *s) { free(s); }
