#include "pocketlinux_qemu_bridge.h"
#include "qemu_launcher.h"

#include <limits.h>
#include <stdint.h>
#include <stdio.h>
#include <string.h>
#include <unistd.h>
#include <sys/socket.h>
#include <sys/un.h>
#include <stddef.h>

#define POCKETLINUX_CONSOLE_COUNT 12

static int connect_unix_socket(const char *path) {
    if (path == NULL || strlen(path) >= sizeof(((struct sockaddr_un *)0)->sun_path)) {
        return -1;
    }

    int fd = socket(AF_UNIX, SOCK_STREAM, 0);
    if (fd < 0) {
        return -1;
    }

    struct sockaddr_un address;
    memset(&address, 0, sizeof(address));
    address.sun_family = AF_UNIX;
    strlcpy(address.sun_path, path, sizeof(address.sun_path));
#if defined(__APPLE__)
    address.sun_len = (uint8_t)(offsetof(struct sockaddr_un, sun_path) + strlen(address.sun_path) + 1);
#endif

    socklen_t addressLength = (socklen_t)(offsetof(struct sockaddr_un, sun_path) + strlen(address.sun_path) + 1);
    if (connect(fd, (struct sockaddr *)&address, addressLength) != 0) {
        close(fd);
        return -1;
    }
    return fd;
}

static void make_socket_path(char *destination, size_t capacity,
                             const char *directory, const char *name) {
    size_t length = directory ? strlen(directory) : 0;
    const char *separator = length > 0 && directory[length - 1] == '/' ? "" : "/";
    snprintf(destination, capacity, "%s%s%s.sock", directory ? directory : "", separator, name);
}

void pocketlinux_start_qemu(const char *qemu_path,
                            const char *kernel_path,
                            const char *initrd_path,
                            const char *firmware_directory,
                            const char *disk_path,
                            const char *shared_folder_path,
                            const char *memory_value,
                            const char *socket_directory,
                            const char *serial_log_path,
                            unsigned int vcpus) {
    char monitor_path[PATH_MAX];
    char agent_path[PATH_MAX];
    char control_path[PATH_MAX];
    char serial_path[PATH_MAX];
    char management_path[PATH_MAX];
    char console_paths_storage[POCKETLINUX_CONSOLE_COUNT][PATH_MAX];
    const char *console_paths[POCKETLINUX_CONSOLE_COUNT];

    make_socket_path(monitor_path, sizeof(monitor_path), socket_directory, "monitor");
    make_socket_path(agent_path, sizeof(agent_path), socket_directory, "agent");
    make_socket_path(control_path, sizeof(control_path), socket_directory, "control");
    make_socket_path(serial_path, sizeof(serial_path), socket_directory, "serial");
    make_socket_path(management_path, sizeof(management_path), socket_directory, "management");

    for (unsigned int index = 0; index < POCKETLINUX_CONSOLE_COUNT; index++) {
        char name[32];
        snprintf(name, sizeof(name), "hvc%u", index);
        make_socket_path(console_paths_storage[index], sizeof(console_paths_storage[index]),
                         socket_directory, name);
        console_paths[index] = console_paths_storage[index];
    }

    // TCTI is selected deliberately: it interprets translated guest code and
    // does not require a JIT entitlement, debugger attachment, or code signing.
    run_background_qemu(qemu_path, kernel_path, initrd_path, firmware_directory,
                        disk_path, shared_folder_path, NULL, memory_value,
                        monitor_path, console_paths, agent_path, control_path,
                        serial_path, serial_log_path, management_path,
                        false, true, false, 64, 0, vcpus);
}

int pocketlinux_connect_console(const char *socket_directory) {
    char path[PATH_MAX];
    make_socket_path(path, sizeof(path), socket_directory, "hvc0");
    return connect_unix_socket(path);
}

ssize_t pocketlinux_console_read(int file_descriptor, char *buffer, size_t capacity) {
    return read(file_descriptor, buffer, capacity);
}

ssize_t pocketlinux_console_write(int file_descriptor, const char *text) {
    if (text == NULL) {
        return -1;
    }

    size_t remaining = strlen(text);
    const char *cursor = text;
    size_t total = remaining;
    while (remaining > 0) {
        ssize_t written = write(file_descriptor, cursor, remaining);
        if (written <= 0) {
            return written;
        }
        cursor += written;
        remaining -= (size_t)written;
    }
    return (ssize_t)total;
}

void pocketlinux_close_socket(int file_descriptor) {
    if (file_descriptor >= 0) {
        shutdown(file_descriptor, SHUT_RDWR);
        close(file_descriptor);
    }
}

int pocketlinux_monitor_command(const char *socket_directory, const char *command) {
    char path[PATH_MAX];
    make_socket_path(path, sizeof(path), socket_directory, "management");
    int fd = connect_unix_socket(path);
    if (fd < 0) {
        return -1;
    }

    char line[256];
    int length = snprintf(line, sizeof(line), "%s\n", command ? command : "quit");
    int result = length > 0 ? (int)write(fd, line, (size_t)length) : -1;
    close(fd);
    return result;
}
