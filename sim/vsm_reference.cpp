// Standalone fixture for the local MAME TMS6100 command handler.
// No framework, edge detection or multi-chip timing in this comparison.
#include <cstdint>
#include <cstdio>
#include <cstdlib>

using u8 = std::uint8_t;
using u16 = std::uint16_t;

// MAME uses bitswap only for the unrelated Mitsubishi part.
template<int N, class... Args> u8 bitswap(Args...) { std::abort(); }

struct tms6100_device {
    static constexpr bool m_reverse_bits = false, m_4bit_mode = false;
    static constexpr unsigned m_rommask = 0xffff;
    u8 m_rom[65536];
    unsigned m_address = 0;
    u8 m_sa = 0, m_count = 0, m_prev_cmd = 0, m_add = 0, m_data = 0;
    void handle_command(u8 cmd);
};

#include "mame_handler.inc"

int main() {
    tms6100_device chip;
    auto *file = std::fopen("voice.hex", "r");
    if (!file) return 1;
    for (auto &byte : chip.m_rom) byte = 0xff;
    for (int i = 0; i < 16384; ++i)
        if (std::fscanf(file, "%hhx", &chip.m_rom[i]) != 1) return 1;
    std::fclose(file);
    unsigned op;
    while (std::scanf("%x", &op) == 1) {
        chip.m_add = (op >> 2) & 15;
        chip.handle_command(op & 3);
        if (op & 64) std::putchar((chip.m_data & 8) ? '1' : '0');
    }
}
