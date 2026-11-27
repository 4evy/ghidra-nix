_Static_assert(sizeof(void *) == $pointer_size, "Windows pointer width");
_Static_assert(sizeof(long) == 4, "Windows long width");
_Static_assert(sizeof(WCHAR) == 2, "Windows WCHAR width");
_Static_assert(sizeof(OVERLAPPED) == $overlapped_size, "OVERLAPPED layout");
_Static_assert(sizeof(UNICODE_STRING) == $unicode_string_size, "UNICODE_STRING layout");
_Static_assert(sizeof(OBJECT_ATTRIBUTES) == $object_attributes_size, "OBJECT_ATTRIBUTES layout");
_Static_assert(__builtin_types_compatible_p(__typeof__(&CreateFileW), HANDLE (WINAPI *)(LPCWSTR, DWORD, DWORD, LPSECURITY_ATTRIBUTES, DWORD, DWORD, HANDLE)), "CreateFileW signature and calling convention");
_Static_assert(__builtin_types_compatible_p(__typeof__(&socket), SOCKET (WSAAPI *)(int, int, int)), "socket signature and calling convention");
