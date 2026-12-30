// SPDX-License-Identifier: GPL-2.0-or-later
// Builds, in memory, an initramfs whose /init is a hand-assembled AArch64 program.
// It prints one line to /dev/kmsg and to stdout, then sleeps.
#pragma once
#include <cstdint>
#include <cstdio>
#include <cstring>
#include <string>
#include <vector>

namespace droid {

inline void put(std::vector<uint8_t> &out, uint64_t value, int bytes) {
    for (int i = 0; i < bytes; ++i) out.push_back(static_cast<uint8_t>(value >> (8 * i)));
}

inline std::vector<uint8_t> init_elf() {
    static const char path[] = "/dev/kmsg";
    static const char message[] = "DroidIOS: hello from Linux userspace\n";
    constexpr uint32_t length = sizeof(message) - 1;
    constexpr uint32_t svc = 0xD4000001;
    constexpr int words = 20;
    constexpr int path_at = words * 4;
    constexpr int message_at = path_at + sizeof(path);
    constexpr int time_at = (message_at + sizeof(message) + 7) & ~7;

    std::vector<uint32_t> code;
    auto movz = [&](uint32_t reg, uint32_t imm) { code.push_back(0xD2800000u | (imm << 5) | reg); };
    auto adr = [&](uint32_t reg, int target) {
        const uint32_t offset = static_cast<uint32_t>(target - static_cast<int>(code.size()) * 4);
        code.push_back(0x10000000u | ((offset & 3u) << 29) | (((offset >> 2) & 0x7FFFFu) << 5) | reg);
    };

    code.push_back(0x92800000u | (99u << 5));  // x0 = -100 (AT_FDCWD)
    adr(1, path_at);
    movz(2, 1);  // O_WRONLY
    movz(3, 0);
    movz(8, 56);  // openat
    code.push_back(svc);
    adr(1, message_at);  // x0 is the /dev/kmsg descriptor
    movz(2, length);
    movz(8, 64);  // write
    code.push_back(svc);
    movz(0, 1);  // stdout
    adr(1, message_at);
    movz(2, length);
    movz(8, 64);
    code.push_back(svc);
    adr(0, time_at);  // loop: nanosleep
    movz(1, 0);
    movz(8, 101);
    code.push_back(svc);
    code.push_back(0x17FFFFFCu);  // back 4 instructions

    constexpr uint64_t base = 0x400000;
    constexpr uint64_t header = 64 + 56;
    const uint64_t total = header + time_at + 16;

    std::vector<uint8_t> elf = {0x7F, 'E', 'L', 'F', 2, 1, 1, 0, 0, 0, 0, 0, 0, 0, 0, 0};
    put(elf, 2, 2);              // ET_EXEC
    put(elf, 183, 2);            // AArch64
    put(elf, 1, 4);
    put(elf, base + header, 8);  // entry
    put(elf, 64, 8);             // program header offset
    put(elf, 0, 8);
    put(elf, 0, 4);
    put(elf, 64, 2);
    put(elf, 56, 2);
    put(elf, 1, 2);
    put(elf, 0, 2);
    put(elf, 0, 2);
    put(elf, 0, 2);
    put(elf, 1, 4);              // PT_LOAD
    put(elf, 5, 4);              // read + execute
    put(elf, 0, 8);
    put(elf, base, 8);
    put(elf, base, 8);
    put(elf, total, 8);
    put(elf, total, 8);
    put(elf, 0x1000, 8);
    for (const uint32_t word : code) put(elf, word, 4);
    elf.insert(elf.end(), path, path + sizeof(path));
    elf.insert(elf.end(), message, message + sizeof(message));
    elf.resize(header + time_at, 0);
    put(elf, 3600, 8);  // timespec seconds
    put(elf, 0, 8);
    return elf;
}

inline void cpio_entry(std::vector<uint8_t> &out, const std::string &name, uint32_t mode,
                       const std::vector<uint8_t> &data, uint32_t major, uint32_t minor) {
    static uint32_t inode = 1;
    char header[111];
    std::snprintf(header, sizeof(header),
                  "070701%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X%08X",
                  inode++, mode, 0u, 0u, 1u, 0u, static_cast<uint32_t>(data.size()), 0u, 0u, major, minor,
                  static_cast<uint32_t>(name.size() + 1), 0u);
    out.insert(out.end(), header, header + 110);
    out.insert(out.end(), name.begin(), name.end());
    out.push_back(0);
    while (out.size() % 4) out.push_back(0);
    out.insert(out.end(), data.begin(), data.end());
    while (out.size() % 4) out.push_back(0);
}

inline std::vector<uint8_t> initramfs() {
    std::vector<uint8_t> out;
    cpio_entry(out, "dev", 0040755, {}, 0, 0);
    cpio_entry(out, "dev/console", 0020600, {}, 5, 1);
    cpio_entry(out, "dev/kmsg", 0020600, {}, 1, 11);
    cpio_entry(out, "init", 0100755, init_elf(), 0, 0);
    cpio_entry(out, "TRAILER!!!", 0, {}, 0, 0);
    while (out.size() % 512) out.push_back(0);
    return out;
}

}  // namespace droid
