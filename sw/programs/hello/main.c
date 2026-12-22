#include "pulsar.h"

int main(void)
{
    puts_("Hello from Pulsar RV32I!\n");
    puts_("switches = 0x");
    put_hex(SW);
    puts_("\ncycles so far: ");
    put_dec(CYCLE);
    puts_("\n");
    LEDR = SW;
    return 0;
}
