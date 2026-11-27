#include <xboxkrnl/xboxkrnl.h>
_Static_assert(sizeof(void *) == 4, "Xbox pointers are 32-bit");
_Static_assert(sizeof(LONG) == 4, "Xbox LONG is 32-bit");
_Static_assert(sizeof(ULONG) == 4, "Xbox ULONG is 32-bit");
_Static_assert(sizeof(WCHAR) == 2, "Xbox WCHAR is 16-bit");
_Static_assert(sizeof(LARGE_INTEGER) == 8, "Xbox LARGE_INTEGER is 64-bit");
_Static_assert(sizeof(OBJECT_ATTRIBUTES) == 12, "Xbox object attributes");
_Static_assert(sizeof(IO_STATUS_BLOCK) == 8, "Xbox I/O status block");
unsigned long ghidra_types_anchor = 1;
