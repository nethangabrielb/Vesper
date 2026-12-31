#define _GNU_SOURCE
#include <errno.h>
#include <poll.h>
#include <stdint.h>
#include <stdlib.h>
#include <sys/syscall.h>
#include <unistd.h>

int32_t blood_guestpty_pidfd_open(int32_t pid) {
#ifdef SYS_pidfd_open
    if (pid <= 0) return -1;
    long fd = syscall(SYS_pidfd_open, (int)pid, 0u);
    return fd >= 0 ? (int32_t)fd : -1;
#else
    (void)pid;
    return -1;
#endif
}

uint32_t blood_guestpty_getuid(void) {
    return (uint32_t)getuid();
}

int32_t blood_guestpty_poll(
    const int32_t *fds,
    const int16_t *events,
    int16_t *revents,
    uint64_t count,
    int32_t timeout_ms
) {
    if (count == 0u || !fds || !events || !revents || count > 1024u) return -EINVAL;
    struct pollfd stack_pfds[64];
    struct pollfd *pfds = count <= 64u
        ? stack_pfds
        : (struct pollfd *)malloc((size_t)count * sizeof(struct pollfd));
    if (!pfds) return -ENOMEM;
    for (uint64_t i = 0u; i < count; i++) {
        pfds[i].fd = (int)fds[i];
        pfds[i].events = (short)events[i];
        pfds[i].revents = 0;
    }
    int rc = poll(pfds, (nfds_t)count, (int)timeout_ms);
    int saved_err = errno;
    if (rc >= 0) {
        for (uint64_t i = 0u; i < count; i++) {
            revents[i] = (int16_t)pfds[i].revents;
        }
    }
    if (pfds != stack_pfds) free(pfds);
    return rc < 0 ? -saved_err : (int32_t)rc;
}
