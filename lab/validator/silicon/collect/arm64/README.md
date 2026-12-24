# Measuring ARM64 on an Apple M4 Max

Run these in the collector directory. Use a known SSH host name as the first argument or use `local` on the Mac. The machine running the scripts needs Bash, LuaJIT and tar. The Mac needs Apple's command line developer tools. Measurements require SME2 and a 64-byte streaming vector length. The runner creates temporary files, checks the machine and vector length and puts a five-second alarm on each test process.

```sh
bash run HOST > hardware.txt
bash run HOST alignment > alignment.txt
bash run HOST whole /path/to/lab/validator/src/WitnessConj77.antt > whole.txt
```

Use a fresh output name. The scripts only print records after a successful run. Keep the source and measurements together. The date is UTC. The processor and OS version come from the host. System updates and toolchain changes can change the code layout. Check freshness separately from comparing the model with the measurements.

## Single instructions

Each row of cases.txt names a decoder form, a case, operands A and B, an NZCV nibble, a predicate bitmap, expected entry and exit streaming mode, then the instruction to assemble. A seeds x1, x7 and x10. B seeds x2 and x8. The assembly uses the mode fields to choose legal instructions to save registers. It reads the actual SVCR independently. The recorded word comes from the compiled instruction at the measured PC. Distinct landing labels record the path taken by a branch. NOP in both modes checks that capture preserves the state.

All numeric fields except svl are hexadecimal. Addresses use a virtual memory window at 0x100000 and a code page at 0x400000. SP begins 64 bytes into the 256-byte window. X9 points to offset 80, and x27 to snapshot storage outside it at offset 512. All other initial general values are numbers except the return target of RET. Register x18 is left alone and must be zero here. x lists x0 through x30 as 16 hexadecimal digits each. v lists v0 through v31 in increasing byte-lane order. z0, z1 and p0 use the same byte order, with bit 0 of p0 the first lane. They are observed only in streaming mode. Memory is in increasing address order. The low 16 bytes of each Z register give the V view while streaming. The harness saves z0 and z1 in full. No register test writes x27. No Linux system call runs here.

## Caller

The whole test copies the 1,280 bytes of the captured code section at the original page offset, checks the linked bytes before calling them, supplies the warm capability value at its relative address and traps if the cold external call is reached. It runs the code of main and its callees in a test process. It does not exercise the original loader, symbol resolution, data initialization or the cold path.

Results include x19 through x29, d8 through d15 and SP before and after return. Values are numeric hex in register order. SP is relative to an initial value of 131072. The changed bitmap has one bit per register in the same order starting with x19 at bit 0 and ending with SP at bit 19. The test requires the original, NEON and reordered loads to preserve every value. Each deliberately incorrect variant must change exactly the designated fields. All twelve calls must return 171 with streaming and ZA disabled.

## Alignment

The same address inside an allocated stack frame is used three ways. It succeeds with aligned SP and offset 8, then through x9 with misaligned SP. The last load uses the misaligned SP directly. The signal handler converts SIGBUS to exit status 110 on the tested Mac.
