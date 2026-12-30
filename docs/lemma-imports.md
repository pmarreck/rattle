# What we learned from the import test timeout

A contract can look simpler than it really is if it imports a proof that a reader was told they could skip. The compiler suite looks for those imports, including references through parent modules. On December 28 that check ran out of time during the full suite. We reproduced long waits for reads. We never reproduced the 600-second timeout or sampled the disk during that timeout.

The old test repeatedly opened individual files. The new build action reads the declared sources once and writes a stream. The timed test checks each path, byte count and file boundary as it reads that stream. The 600-second limit still applies to the test. **Packing takes time outside that limit.** A slow disk can still delay the build.

## What we measured on x86-64 Linux

Each row is one successful run outside the Bazel test runner. The first three used separate copies for the old test and packer, then scanned the newly written stream. Rows four through six ran during other builds. In row five we reused the first row’s copy about two hours and 17 minutes later. We do not know how much remained in memory. The different conditions rule out a speedup estimate.

| Work | Elapsed seconds | CPU seconds | Seconds stalled on I/O | Host data misses | Load at start | Host I/O pressure |
|---|---:|---:|---:|---:|---:|---:|
| Old test | 38.35 | 5.61 | 25.64 | 17,424 | 5.48 | n/a |
| Prototype packer | 20.91 | 2.77 | 12.16 | 17,542 | 6.64 | n/a |
| Prototype scan, warm stream | 0.81 | 0.90 | 0.00 | 0 | 6.30 | n/a |
| Revised scan under load | 2.37 | 0.94 | 0.75 | 345 | 50.97 | n/a |
| Old test under load | 33.43 | 5.19 | 13.72 | 25,794 | 36.25 | n/a |
| Relocated scan under load, cold stream | 3.08 | 1.48 | 0.90 | 131 | 170.29 | 0.00% |
| Direct scan of a cold copy | 1.96 | 1.04 | 0.81 | 125 | 20.63 | 6.20% |

CPU is user plus system time. Stall time is the increase in the service's Linux `io.pressure` full counter. Load is the one-minute average. Host I/O pressure is the first Linux `full avg10` reading. We give it for the last two runs. ZFS demand data misses include other work on the host.

In row six, the scanner's own `read_bytes` counter rose across nine samples, from 1,851,392 to 48,398,336. That supports a cold read through the scan. It gives neither the exact fraction cached nor the physical bytes read by the disk. Other compilers kept the host busy. The entire scan process tree was charged 48,706,048 bytes of input. The pool averaged 7.2 ms per read in the sampled intervals. We cannot compare that with storage conditions during the original timeout.

We collected system call counts in separate runs. Successful opens include directories, repeated opens and support files. Bytes are the total returned by read, readv and pread64, including pipes. They differ from physical disk traffic.

| Trace | Successful opens | Reads | Bytes returned |
|---|---:|---:|---:|
| Old test outside Bazel | 52,047 | 146,682 | 355,749,975 |
| Prototype packer outside Bazel | 17,803 | 35,603 | 130,597,971 |
| Revised test in Bazel's Linux sandbox | 115 | 10,883 | 203,569,096 |
| Relocated test in Bazel's Linux sandbox | 115 | 9,440 | 203,569,100 |

Both traced Bazel tests followed direct scans and reused packed streams. The revised scan used the current awk programs before their move to `tools/lemmas`. The shell script changed its input directory in that move.

After row six, Bazel ran the relocated test without a cached test result. It opened the stream once and read all 130,700,353 bytes in 125 reads. The test passed in 3.1 seconds with the stream already warm. Bazel reported 78.35 seconds overall. The service recorded 36.36 seconds of I/O stalls across the whole follow-up. Analysis and other work outside the timed test can still take much longer than the scan.

## One scan from storage and three repeats on December 30

Before the trial we set a threshold of 40,000,000 bytes of input charged to the scan’s process tree. We call a scan cold at or above that threshold and warm below it. A missing or invalid count leaves the result unclassified. The count includes work by other commands in the test. Samples of the scanner alone can miss either end of the read. They help us interpret the result. A run qualifies as under load if the one-minute load average at the start exceeds 25.

The direct scan in row seven used a byte-identical copy written with direct I/O and left unread until the scan. We compared all four files afterward. Preparing the copy reads the original and can warm it. We measured the scan separately from both packing and copying.

On this host, a reviewer tried the copy method first on two other inputs, each 130,700,353 bytes long. Each trial used a new file. A simple GNU awk reader recorded its own Linux `read_bytes` after each pass. The counter measures storage reads charged to the process. It cannot tell us how many bytes the drive transferred.

| Input | First read of buffered copies | First read of direct-I/O copies | Second read of the same direct-I/O copies |
|---|---:|---:|---:|
| Source text | 0, 0, 0 | 47,792,128 / 47,792,128 / 48,324,608 | 0, 0, 0 |
| Base64 text from random bytes | 0, 0, 0 | 172,335,104 / 177,078,272 / 181,821,440 | 0, 0, 0 |

Linux can charge more bytes than the size of the file, as the second row shows. On this compressed filesystem the packed stream occupied 47,362 blocks of 512 bytes, about 24 MB. The earlier cold scan was charged about 48 MB. We chose the 40,000,000-byte cutoff from the earlier scan, before running these controls. In the controls with source text it separates readings near 48 MB from zero. We cannot infer how much of the file was in memory.

The result was **cold, below the load criterion**. The scan took 1.96 seconds at a load of 20.63 and 6.20% host I/O pressure. GNU time reported 94,064 input blocks, or 48,160,768 bytes charged to the scan’s process tree. The scanner’s own `read_bytes` rose by 44,122,112 over 14 samples. The copy took another 2.927 seconds.

On the same code we then ran `//compiler:lemmas_test` three times in the Linux sandbox. All three passed. Bazel reported 1.4, 1.2 and 1.0 seconds for the tests and 9.588, 9.089 and 9.087 seconds overall. Each run reused the packed stream and executed the test with cached test results disabled. These repeats tell us nothing about cold reads.

A reviewer later tried the recipe below against the existing build, omitting the build command. That unplanned check passed in 1.78 seconds with 47,767,552 bytes charged, a load of 29.75 and 4.24% host I/O pressure, meeting both thresholds by chance without changing the planned result.

## Which inputs matched

The old test directory contained 17,799 files under `compiler/` and `tools/`, including the test launcher and its shell script. Removing those two paths left exactly the 17,797 paths packed from the declared groups. The command-line packer used sorted paths. Bazel emitted a different order. After sorting whole records by path, we compared the two streams byte for byte, including the file contents. Both were 130,700,353 bytes.

The hashes below identify the measured sources. Editing a packed file changes both hashes.

| SHA-256 of the stream | Order |
|---|---|
| `37441714de34e1c1426e4b20214278774077cc4eb68abb164dcb1aa34fcf46eb` | Bytewise path order |
| `c79fedc23be5fad92e0f7a4d85646550e27d6e3aa1ac69f0f4d6c952bf117198` | Bazel action order |

The original and relocated scripts agreed on 32 small cases, eight accepted and 24 refused. Cases included nested lemma directories, references through a parent, a linked file and names containing spaces or non-ASCII characters. This finite comparison does not establish equivalence for every input. For example, the new script keeps files separate even if one ends without a newline.

## Repeat the checks

Run `bash lab/lemmas/check` from the repository root for the checkout scan and refusal controls. It examines relevant tracked and unignored new files, including ones missing from the Bazel groups. To exercise the declared groups, use the project's Bazel setup and run these commands from `rattle/`.

```sh
bazel test --define=checked=off --nocache_test_results \
  --strategy=TestRunner=sandboxed //compiler:lemmas_test
wc -lc bazel-bin/tools/lemmas/lemmas.names
# Hashing reads the whole stream. Do this after any cold measurement.
sha256sum bazel-bin/tools/lemmas/lemmas.sources
```

Disabling cached test results still allows Bazel to reuse the pack action and the operating system to serve files from memory.

To try the separate direct scan on Linux, start in `rattle/` with GNU awk, GNU time and GNU coreutils available. Use a filesystem that accepts direct writes. Keep the new directory on that filesystem. The directory below is left in place for inspection.

```sh
(
set -eu
bazel build --define=checked=off //compiler:lemmas_test
files=$PWD/bazel-bin/compiler/lemmas_test.runfiles/_main/tools/lemmas
mkdir -p "$PWD/../.work"
trial=$(mktemp -d "$PWD/../.work/lemma-trial.XXXXXXXX")
mkdir -p "$trial/tools/lemmas" "$trial/tmp"
cd "$trial"
cp -L "$files/lemmas_test.sh" "$files/lemmas_scan.awk" "$files/lemmas.names" tools/lemmas/
dd if="$files/lemmas.sources" of=tools/lemmas/lemmas.sources bs=1M oflag=direct conv=fsync
cat /proc/loadavg /proc/pressure/io
env TEST_TMPDIR="$trial/tmp" LC_ALL=C time -v -o direct.time \
  timeout 600 bash tools/lemmas/lemmas_test.sh
cat direct.time
for part in lemmas_test.sh lemmas_scan.awk lemmas.names lemmas.sources; do
  cmp "$files/$part" "tools/lemmas/$part"
done
)
```

Multiply the `File system inputs` count in `direct.time` by 512 for the input charged to the scan on Linux. Direct I/O alone cannot tell you whether the scan needed storage.
