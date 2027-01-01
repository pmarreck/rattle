# shellcheck shell=bash
# One set of inputs for the theorem tests and the linked cost reports.
layout_inputs() (
work=$1
# Forming an address can stop on a layout overflow. Charge the address
# itself in either case. It never copies the entire pointed-to value.
{
  echo '#![bounded]'
  echo 'struct T0 { x: u8 }'
  for ((i=1; i<=34; i++)); do echo "struct T$i { x: T$((i-1)) }"; done
  cat <<'END'
fn nth(xs: &[T34], i: usize) -> &T34
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
fn width(xs: &[T34]) -> usize
    cost steps { 64 } cost mem_bytes { 0 } cost space { 512 }
{ xs.len() }
END
} > "$work/deep.rt"
# Include a generic type defined in a second crate with a field from a third.
cat > "$work/base.rt" <<'END'
pub struct Unit2 { pub lo: u8, pub hi: u8 }
END
cat > "$work/other.rt" <<'END'
pub struct Thing { pub tag: u8 }
pub struct Pair<A, B> { pub first: A, pub second: B, pub extra: base::Unit2 }
pub enum Kind { Empty, Data(u32) }
END
cat > "$work/addresses.rt" <<'END'
#![bounded]
struct Local { tag: u8 }
fn foreign(xs: &[other::Thing], i: usize) -> &other::Thing
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
fn local(xs: &[Local], i: usize) -> &Local
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
fn optional(xs: &[Option<u8>], i: usize) -> &Option<u8>
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
fn generic(xs: &[other::Pair<base::Unit2, u16>], i: usize) -> &other::Pair<base::Unit2, u16>
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
fn variant(xs: &[other::Kind], i: usize) -> &other::Kind
    requires { i < length xs.now }
    cost steps { 256 } cost mem_bytes { 0 } cost space { 512 }
{ &xs[i] }
END
)
