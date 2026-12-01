#ifndef POCKETLINUX_QEMU_BRIDGE_H
#define POCKETLINUX_QEMU_BRIDGE_H

#include <stddef.h>
#include <sys/types.h>

#ifdef __cplusplus
extern "C" {
#endif

void pocketlinux_start_qemu(const char *qemu_path,
                            const char *kernel_path,
                            const char *initrd_path,
                            const char *firmware_directory,
                            const char *disk_path,
                            const char *shared_folder_path,
                            const char *memory_value,
                            const char *socket_directory,
                            const char *serial_log_path,
                            unsigned int vcpus);

int pocketlinux_connect_console(const char *socket_directory);
ssize_t pocketlinux_console_read(int file_descriptor, char *buffer, size_t capacity);
ssize_t pocketlinux_console_write(int file_descriptor, const char *text);
void pocketlinux_close_socket(int file_descriptor);
int pocketlinux_monitor_command(const char *socket_directory, const char *command);

#ifdef __cplusplus
}
#endif

#endif
