// Copyright 2026 Anthropic PBC
// SPDX-License-Identifier: Apache-2.0

//! The process-level system calls that std does not offer safely: an exit status in place of an abort where memory runs out
//! ([`exit_where_memory_ran_out`]), no huge pages ([`no_huge_pages`]), an exit that runs nothing more ([`exit_now`]), a
//! terminal for a test ([`terminal`]), and two questions about processes. Each unsafe block carries its safety argument; nothing here touches antt's own data.
#![allow(unsafe_code)]
#![deny(unsafe_op_in_unsafe_fn, clippy::undocumented_unsafe_blocks)]

/// End this process NOW with `code`: no destructors, no atexit handlers, no flushing beyond what
/// the caller did. For a thread that must end the whole process (the watcher of what the process holds).
pub fn exit_now(code: u8) -> ! {
    // SAFETY: _exit never returns and touches no Rust state.
    unsafe { libc::_exit(i32::from(code)) }
}

/// Install `handler` for `sig` (SIG_IGN, SIG_DFL or a function), asserting in debug builds that the
/// kernel accepted it.
#[cfg(unix)]
fn set_signal(sig: libc::c_int, handler: libc::sighandler_t) {
    // SAFETY: signal(2) with a valid disposition; installing one has no memory preconditions
    // (what a HANDLER may do is argued where the handler is defined).
    let previous = unsafe { libc::signal(sig, handler) };
    debug_assert_ne!(previous, libc::SIG_ERR, "signal({sig}) refused");
}

/// From now on, a thread that aborts the process while its `errno` says "out of memory" writes `says` to standard error
/// and ends the process with status `code`, where the process would die of SIGABRT (a shell shows that as 134).
///
/// Where code that cannot go on without memory is refused it (a `Vec` that grows, a `Box`, a `String`), Rust prints
/// "memory allocation of N bytes failed" and aborts. Stable Rust offers no hook there, so the abort's signal is caught.
/// `abort(3)` raises it on the thread that calls it. What tells this abort from another is that thread's `errno`: the
/// system call that refused the allocator memory left ENOMEM there, and between the refusal and the abort Rust as a
/// rule only writes its line. To look at each allocation's result instead can be made exact, and was measured: about one
/// instruction in a hundred more, in every run.
///
/// Any other abort kills the process by the signal, as before: a bug in the program, a SIGABRT sent from outside.
///
/// The test is not exact, either way. It can miss: if Rust's line cannot be written (standard error is closed, or its
/// reader has gone), or Rust prints a backtrace after it (RUST_BACKTRACE is set), or the allocator refuses a size without asking the system, `errno` says something else, and the
/// process dies of the signal as before. And it can take too much: `errno` keeps its value until something else on the
/// thread sets it, so an abort after a refusal that the thread recovered from (a `try_reserve` that failed) is taken
/// for want of memory if nothing has set it in between. Rust's own line above `says`, or its absence, still tells the
/// two apart.
///
/// Forked children inherit the handler, and the forking thread's `errno`. Call it once; a second call changes nothing.
pub fn exit_where_memory_ran_out(code: u8, says: &'static str) {
    #[cfg(not(unix))]
    {
        let _ = (code, says);
        return;
    }
    #[cfg(unix)]
    {
        static ENDS: std::sync::OnceLock<(u8, &'static str)> = std::sync::OnceLock::new();
        if ENDS.set((code, says)).is_err() {
            return;
        }
        extern "C" fn on_abort(_: libc::c_int) {
            // (it reads the calling thread's errno and allocates nothing)
            let refused = std::io::Error::last_os_error().raw_os_error() == Some(libc::ENOMEM);
            if refused && let Some((code, says)) = ENDS.get() {
                // SAFETY: write and _exit are async-signal-safe (OnceLock::get is an acquire load of an initialized
                // cell); `says` is a static string, read for its own length; _exit never returns.
                unsafe {
                    libc::write(2, says.as_ptr().cast(), says.len());
                    libc::_exit(i32::from(*code));
                }
            }
            // SAFETY: signal and raise are async-signal-safe. The signal takes its default course.
            unsafe {
                libc::signal(libc::SIGABRT, libc::SIG_DFL);
                libc::raise(libc::SIGABRT);
            }
        }
        set_signal(
            libc::SIGABRT,
            on_abort as extern "C" fn(libc::c_int) as libc::sighandler_t,
        );
    }
}

/// From now on the system gives this process no transparent huge pages, even where its allocator asks for them.
/// Children inherit this. Where the system refuses the call, or is not Linux, nothing changes.
pub fn no_huge_pages() {
    #[cfg(target_os = "linux")]
    {
        let (on, unused): (libc::c_ulong, libc::c_ulong) = (1, 0);
        // SAFETY: the call takes and returns plain numbers and touches no memory of ours.
        unsafe { libc::prctl(libc::PR_SET_THP_DISABLE, on, unused, unused, unused) };
    }
}

/// Whether another process group is in the foreground of standard error's terminal.
pub fn is_a_background_job() -> bool {
    #[cfg(unix)]
    {
        // SAFETY: both calls take and return plain numbers and touch no memory of ours.
        let (in_front, own) = unsafe { (libc::tcgetpgrp(libc::STDERR_FILENO), libc::getpgrp()) };
        in_front != -1 && in_front != own
    }
    #[cfg(not(unix))]
    false
}

/// Whether a process with this id exists right now (`kill(pid, 0)`: no signal is sent). A process
/// of another user's counts as existing (EPERM).
pub fn pid_alive(pid: u32) -> bool {
    #[cfg(unix)]
    {
        let Ok(pid) = libc::pid_t::try_from(pid) else {
            return false;
        };
        if pid <= 0 {
            return false;
        }
        // SAFETY: kill with signal 0 performs only the existence and permission check.
        let r = unsafe { libc::kill(pid, 0) };
        r == 0 || std::io::Error::last_os_error().raw_os_error() == Some(libc::EPERM)
    }
    #[cfg(not(unix))]
    {
        let _ = pid;
        false
    }
}

/// A new pseudoterminal: the end that a test reads, and the one that a program under test writes to. No program that this
/// process starts inherits either by accident, since both are closed on exec from the moment that they are opened.
/// Where the last copy of the second is closed, [`ends_a_terminal`] says so of the error that Linux gives a reader of the first.
#[cfg(any(target_os = "linux", target_os = "macos"))]
pub fn terminal() -> std::io::Result<(std::fs::File, std::fs::File)> {
    use std::os::fd::AsRawFd;
    use std::os::unix::ffi::OsStrExt;
    use std::os::unix::fs::OpenOptionsExt;
    // (std opens with O_CLOEXEC)
    let open = |path: &std::path::Path| {
        (std::fs::File::options().read(true).write(true))
            .custom_flags(libc::O_NOCTTY)
            .open(path)
    };
    let ours = open(std::path::Path::new("/dev/ptmx"))?;
    // SAFETY: both calls take the number of a file that `ours` keeps open, and touch no memory of ours.
    if unsafe { libc::grantpt(ours.as_raw_fd()) != 0 || libc::unlockpt(ours.as_raw_fd()) != 0 } {
        return Err(std::io::Error::last_os_error());
    }
    // (into a place of our own: `ptsname` uses one that the whole process shares. macOS writes at most 128 bytes.)
    let mut name = [0u8; 128];
    #[cfg(target_os = "linux")]
    {
        // SAFETY: the call takes the number of an open file, and writes no more than the length of `name` to it.
        let error =
            unsafe { libc::ptsname_r(ours.as_raw_fd(), name.as_mut_ptr().cast(), name.len()) };
        // (it returns the number, and need not set `errno`)
        if error != 0 {
            return Err(std::io::Error::from_raw_os_error(error));
        }
    }
    #[cfg(target_os = "macos")]
    {
        // SAFETY: this request writes 128 bytes, the length of `name`.
        let got = unsafe {
            libc::ioctl(
                ours.as_raw_fd(),
                libc::TIOCPTYGNAME.into(),
                name.as_mut_ptr(),
            )
        };
        if got != 0 {
            return Err(std::io::Error::last_os_error());
        }
    }
    let name = name.split(|&b| b == 0).next().unwrap_or_default();
    let its = open(std::path::Path::new(std::ffi::OsStr::from_bytes(name)))?;
    Ok((ours, its))
}

/// Whether `error`, of reading the first end of a [`terminal`], says that nobody has the second end open any more.
#[cfg(any(target_os = "linux", target_os = "macos"))]
pub fn ends_a_terminal(error: &std::io::Error) -> bool {
    error.raw_os_error() == Some(libc::EIO)
}
