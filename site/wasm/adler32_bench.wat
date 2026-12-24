;; Copyright 2026 Peter Marreck / Mecha LLC
;; SPDX-License-Identifier: AGPL-3.0-only
;;
;; Honest apples-to-apples WebAssembly RFC 1950 Adler-32 benchmark comparing:
;;   1. `adler32_checked(ptr, len, cap, sp, stack_floor)`:
;;      runs NMAX=5552 chunked RFC 1950 Adler-32 with explicit per-byte runtime
;;      bounds checks (`ptr + i >= cap` -> trap) and per-iteration stack-guard
;;      checks (`sp < stack_floor` -> trap), modeling unproved runtime guards.
;;   2. `adler32_bce(ptr, len)`:
;;      runs the EXACT SAME NMAX=5552 chunked RFC 1950 Adler-32 loop with runtime
;;      bounds checks and stack guards eliminated (safe once AnTT proves
;;      `ptr + len <= cap` and O(1) constant stack space).

(module
  (memory (export "memory") 16) ;; 1 MiB linear memory

  (func (export "adler32_checked")
        (param $ptr i32) (param $len i32) (param $cap i32) (param $sp i32) (param $floor i32)
        (result i32)
    (local $s1 i32)
    (local $s2 i32)
    (local $i i32)
    (local $chunk_end i32)
    (local $addr i32)

    (local.set $s1 (i32.const 1))
    (local.set $s2 (i32.const 0))
    (local.set $i (i32.const 0))

    (block $outer_done
      (loop $outer
        (br_if $outer_done (i32.ge_u (local.get $i) (local.get $len)))

        ;; chunk_end = min(len, i + 5552)
        (local.set $chunk_end (i32.add (local.get $i) (i32.const 5552)))
        (if (i32.gt_u (local.get $chunk_end) (local.get $len))
          (then (local.set $chunk_end (local.get $len))))

        (block $inner_done
          (loop $inner
            (br_if $inner_done (i32.ge_u (local.get $i) (local.get $chunk_end)))

            ;; Runtime stack-limit guard check
            (if (i32.lt_u (local.get $sp) (local.get $floor))
              (then (unreachable)))

            ;; Runtime per-byte slice bounds check: `addr = ptr + i < cap`
            (local.set $addr (i32.add (local.get $ptr) (local.get $i)))
            (if (i32.ge_u (local.get $addr) (local.get $cap))
              (then (unreachable)))

            (local.set $s1 (i32.add (local.get $s1) (i32.load8_u (local.get $addr))))
            (local.set $s2 (i32.add (local.get $s2) (local.get $s1)))
            (local.set $i (i32.add (local.get $i) (i32.const 1)))
            (br $inner)
          )
        )

        (local.set $s1 (i32.rem_u (local.get $s1) (i32.const 65521)))
        (local.set $s2 (i32.rem_u (local.get $s2) (i32.const 65521)))
        (br $outer)
      )
    )

    (i32.or (i32.shl (local.get $s2) (i32.const 16)) (local.get $s1))
  )

  (func (export "adler32_bce")
        (param $ptr i32) (param $len i32)
        (result i32)
    (local $s1 i32)
    (local $s2 i32)
    (local $p i32)
    (local $end i32)
    (local $chunk_end i32)

    (local.set $s1 (i32.const 1))
    (local.set $s2 (i32.const 0))
    (local.set $p (local.get $ptr))
    (local.set $end (i32.add (local.get $ptr) (local.get $len)))

    (block $outer_done
      (loop $outer
        (br_if $outer_done (i32.ge_u (local.get $p) (local.get $end)))

        ;; chunk_end = min(end, p + 5552)
        (local.set $chunk_end (i32.add (local.get $p) (i32.const 5552)))
        (if (i32.gt_u (local.get $chunk_end) (local.get $end))
          (then (local.set $chunk_end (local.get $end))))

        (block $inner_done
          (loop $inner
            (br_if $inner_done (i32.ge_u (local.get $p) (local.get $chunk_end)))

            ;; Compile-time bounds & stack guards eliminated by AnTT proof
            (local.set $s1 (i32.add (local.get $s1) (i32.load8_u (local.get $p))))
            (local.set $s2 (i32.add (local.get $s2) (local.get $s1)))
            (local.set $p (i32.add (local.get $p) (i32.const 1)))
            (br $inner)
          )
        )

        (local.set $s1 (i32.rem_u (local.get $s1) (i32.const 65521)))
        (local.set $s2 (i32.rem_u (local.get $s2) (i32.const 65521)))
        (br $outer)
      )
    )

    (i32.or (i32.shl (local.get $s2) (i32.const 16)) (local.get $s1))
  )
)
