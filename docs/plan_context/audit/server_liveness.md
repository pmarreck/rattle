# Proving that a server answers

The goal: a server never ends, and yet each request gets a response within a stated number of steps.

This comes from reading the reference, the threat model and the test programs. Nothing here has been built.

## What the contracts can say today

- `always io { P }` holds after each system call. It can say that every response written so far is the right one for its request, in order, and that no more than one request is waiting. It is a safety property, so a server that stops making calls still meets it.
- A synchronous handler that takes a request's bytes and returns the response's can have a termination proof and checked costs.

## What is missing

- `#[total]` code does no ordinary IO, since a system call may block. The reference allows a foreign function that is assumed to return. So a loop that reads, handles and writes with ordinary calls can't be total, and neither can its body.
- We found no clause that says that a next system call happens. A server that reads a request and then runs `loop {}` meets its `always io`. The fixture `tests/programs/endless` spawns a spinning thread.

## A design to try

1. Put all the work in a total, bounded handler with no IO.
2. Add a rule for one outer endless loop: each pass takes at most E steps outside its system calls, and every inner loop has a measure.
3. Require a completed response in the same pass as its request, or within a bounded number of passes. It isn't enough to forbid another read before the response, since a server could go on with other work and never read again.

Together these would say that the server answers each request within a stated number of its own steps. The assumptions have to be explicit: what a partial write or an error means, that system calls return and make progress, that the thread gets to run, and that the stack is large enough. The peer decides how long a read or a write takes, so no contract can bound that without a timeout.

The negative controls are a server that spins after a read, one that reads twice before it answers, one that drops a request, and one whose inner loop doesn't end.
