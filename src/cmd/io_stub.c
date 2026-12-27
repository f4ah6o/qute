#include <errno.h>
#include <stdint.h>
#include <stdio.h>
#include <stdlib.h>
#include <string.h>
#include <sys/stat.h>
#include "moonbit.h"

static char* copy_cstr(moonbit_bytes_t b, int32_t len) {
  if (len <= 0) return NULL;
  char* s = (char*)malloc((size_t)len + 1);
  if (!s) return NULL;
  memcpy(s, b, (size_t)len);
  s[len] = '\0';
  return s;
}

moonbit_bytes_t qute_read_file(moonbit_bytes_t path, int32_t path_len) {
  char* p = copy_cstr(path, path_len);
  if (!p) return moonbit_make_bytes(0, 0);
  FILE* f = fopen(p, "rb");
  free(p);
  if (!f) return moonbit_make_bytes(0, 0);
  if (fseek(f, 0, SEEK_END) != 0) { fclose(f); return moonbit_make_bytes(0, 0); }
  long sz = ftell(f);
  if (sz < 0) { fclose(f); return moonbit_make_bytes(0, 0); }
  rewind(f);
  moonbit_bytes_t out = moonbit_make_bytes((int32_t)sz, 0);
  size_t n = fread(out, 1, (size_t)sz, f);
  fclose(f);
  if (n != (size_t)sz) return moonbit_make_bytes(0, 0);
  return out;
}

int32_t qute_write_file(moonbit_bytes_t path, int32_t path_len,
                        moonbit_bytes_t data, int32_t data_len) {
  char* p = copy_cstr(path, path_len);
  if (!p) return -1;
  FILE* f = fopen(p, "wb");
  free(p);
  if (!f) return -1;
  size_t n = data_len > 0 ? fwrite(data, 1, (size_t)data_len, f) : 0;
  int rc = fclose(f);
  return (n == (size_t)data_len && rc == 0) ? 0 : -1;
}

int32_t qute_mkdir_p(moonbit_bytes_t path, int32_t path_len) {
  char* p = copy_cstr(path, path_len);
  if (!p) return -1;
  for (char* s = p + 1; *s; s++) {
    if (*s == '/') {
      *s = '\0';
      if (mkdir(p, 0755) != 0 && errno != EEXIST) { free(p); return -1; }
      *s = '/';
    }
  }
  int rc = (mkdir(p, 0755) == 0 || errno == EEXIST) ? 0 : -1;
  free(p);
  return rc;
}

void qute_exit(int32_t code) {
  exit(code);
}
