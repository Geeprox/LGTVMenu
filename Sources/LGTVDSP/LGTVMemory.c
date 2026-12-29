#include "LGTVDSP.h"
#include <mach/mach.h>
#include <malloc/malloc.h>

LGTVMemoryStats LGTVGetMemoryStats(void) {
    task_vm_info_data_t vm = {0};
    mach_msg_type_number_t count = TASK_VM_INFO_COUNT;
    kern_return_t status = task_info(mach_task_self(), TASK_VM_INFO, (task_info_t)&vm, &count);
    malloc_statistics_t heap = {0};
    malloc_zone_statistics(NULL, &heap);
    return (LGTVMemoryStats) {
        .footprintBytes = status == KERN_SUCCESS && count >= TASK_VM_INFO_REV1_COUNT ? vm.phys_footprint : 0,
        .heapBytes = heap.size_in_use
    };
}
