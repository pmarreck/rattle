# Measuring x86-64

On Linux with AVX2, a C compiler and LuaJIT:

```sh
bash run > records.txt
```

[cases.lua](cases.lua) lists the cases, and [gen.lua](gen.lua) writes one function for each, which saves the whole state before and after the instruction. `rip` and the window are addresses in that build, so records from two machines can be compared line by line only if the same binary ran on both.
