/* Android の bionic は API 33 未満に backtrace() がない。Spinel のランタイムが使う分だけ空の版を宣言する */
#ifndef BT_SHIM_H
#define BT_SHIM_H
#if defined(__ANDROID__) && __ANDROID_API__ < 33
int backtrace(void **buffer, int size);
char **backtrace_symbols(void *const *buffer, int size);
void backtrace_symbols_fd(void *const *buffer, int size, int fd);
#endif
#endif
