// SPDX-License-Identifier: GPL-2.0-only

#include "vmlinux.h"
#include "hid_bpf.h"
#include "hid_bpf_helpers.h"
#include <bpf/bpf_tracing.h>

#define VID_QUANTA 0x0408
#define PID_TQH_FS 0x3027

#define REPORT_ID_TOUCH 0x02
#define REPORT_SIZE_TOUCH 55

#define CONTACT_COUNT_OFFSET 51
#define CONTACT_COUNT_MAX 5

#define CONTACT_FLAGS_OFFSET 1
#define CONTACT_SIZE 10
#define CONTACT_TIP_SWITCH 0x01

HID_BPF_CONFIG(
    HID_DEVICE(BUS_USB, HID_GROUP_MULTITOUCH,
               VID_QUANTA, PID_TQH_FS)
);

/*
 * Only attach to the touchscreen interface.
 * The vendor interface has a different descriptor.
 */
SEC("syscall")
int probe(struct hid_bpf_probe_args *ctx)
{
    if (ctx->rdesc_size == 594 &&
        ctx->rdesc[53] == 0x05 &&
        ctx->rdesc[54] == 0x0d &&
        ctx->rdesc[59] == 0x85 &&
        ctx->rdesc[60] == REPORT_ID_TOUCH) {
        ctx->retval = 0;
    } else {
        ctx->retval = -22;
    }

    return 0;
}

/*
 * Filter contradictory multitouch reports.
 *
 * The Quanta controller can report a nonzero Contact Count
 * while every contact has its Tip Switch cleared.
 *
 * Passing such a report makes hid-multitouch release
 * the active tracking IDs prematurely.
 */
SEC(HID_BPF_DEVICE_EVENT)
int BPF_PROG(quanta_touch_filter, struct hid_bpf_ctx *ctx)
{
    __u8 *data;
    __u32 active_contacts = 0;

    if (ctx->size != REPORT_SIZE_TOUCH)
        return 0;

    data = hid_bpf_get_data(ctx, 0, REPORT_SIZE_TOUCH);

    if (!data)
        return 0;

    if (data[0] != REPORT_ID_TOUCH)
        return 0;

    /*
     * Count contacts whose Tip Switch is active.
     */
#pragma unroll
    for (int i = 0; i < CONTACT_COUNT_MAX; i++) {
        __u32 offset = CONTACT_FLAGS_OFFSET + (i * CONTACT_SIZE);

        if (data[offset] & CONTACT_TIP_SWITCH)
            active_contacts++;
    }

    __u8 reported_contacts = data[CONTACT_COUNT_OFFSET];

    /*
     * Reject reports claiming more contacts than
     * the number of active Tip Switches.
     */
    if (active_contacts < reported_contacts)
        return -1;

    return 0;
}

HID_BPF_OPS(quanta_touch) = {
    .hid_device_event = (void *)quanta_touch_filter,
};

char _license[] SEC("license") = "GPL";
