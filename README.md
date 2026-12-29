# ghūl compiler runtime library

[![CI/CD](https://img.shields.io/github/actions/workflow/status/ghul-lang/ghul-runtime/cicd.yml?branch=main)](https://github.com/ghul-lang/ghul-runtime/actions/workflows/cicd.yml?query=branch%3Amain)
[![NuGet version (ghul.runtime)](https://img.shields.io/nuget/v/ghul.runtime.svg)](https://www.nuget.org/packages/ghul.runtime/)
[![Release](https://img.shields.io/github/v/release/ghul-lang/ghul-runtime?label=release)](https://github.com/ghul-lang/ghul-runtime/releases)
[![Release Date](https://img.shields.io/github/release-date/ghul-lang/ghul-runtime)](https://github.com/ghul-lang/ghul-runtime/releases) 
[![Issues](https://img.shields.io/github/issues-search/ghul-lang/ghul?query=is%3Aopen%20is%3Aissue%20label%3Aghul-runtime&label=issues)](https://github.com/ghul-lang/ghul/issues?q=is%3Aopen+is%3Aissue+label%3Aghul-runtime) 
[![License](https://img.shields.io/github/license/ghul-lang/ghul-runtime)](https://github.com/ghul-lang/ghul-runtime/blob/main/LICENSE)
[![ghūl](https://img.shields.io/badge/gh%C5%ABl-100%25!-information)](https://ghul.dev)

## What the library provides

This package is the ghūl runtime library: the types every ghūl program needs, and a set of namespaces of general-purpose functions. `use default` imports `Ghul.Pipes`, `Collections`, `Ghul.Math`, `Ghul.NumberTheory` and `Ghul.Functional`, along with `IO.Std.write_line`; the rest are imported by name. This section is a map of what each area is for. Every public member has a doc comment, which the editor shows on hover, and that is where the detail of each function lives.

### Pipes - `Ghul.Pipes`

Functions over any sequence, joined with `|>`. A stage (`filter`, `map`, `take`, `skip`, `zip`, `sort`, ...) returns a new lazy sequence; a terminal (`sum`, `count`, `first`, `find`, `reduce`, `join`, ...) reads it and produces a value. Sources such as `from`, `repeat` and `stream` make sequences out of values.

```ghul
let total = [1, 2, 3, 4, 5] |> filter(x => x % 2 == 0) |> map(x => x * x) |> sum()
let squares = from(1) |> map(n => n * n) |> take(5) |> list()
```

### Collections - `Collections`

`LIST`, `MAP`, `SET` and `ARRAY`, each built from any sequence, and `list()`, which gives a sequence as a read-only list filled as it is read. `mut_list()` gives the same lazy list with elements that can be assigned, inserted and removed by position.

```ghul
let lengths = ["one", "three"] |> map(w => (w, w.length)) |> MAP()
let seen = [3, 1, 3] |> SET()
```

### Text by character - `runes`, `graphemes`, `slice`

`runes` reads a string by Unicode code point and `graphemes` by what a reader sees as one character, so a letter with its accents, an emoji sequence or a flag is one element. `slice` takes part of an array, a list or a string; an array or a list is sliced without copying.

```ghul
let middle = graphemes("héllo") |> list() |> slice(1..4) |> string()
```

### Maths - `Ghul.Math`

The maths functions and constants, the same on .NET, wasm and llvm: rounding, powers and roots, logarithms, trigonometry, the floating-point predicates, and `abs`, `min`, `max` and `clamp` over the numeric types.

```ghul
let distance = sqrt(3.0 * 3.0 + 4.0 * 4.0)
let quarter = pi / 2.0
```

### Number theory - `Ghul.NumberTheory`

Primes, factorization and the integer functions built on them, over `int`, `long` and `bigint` alike. The prime functions share one sieve that grows on demand, so they are not safe to call from more than one thread at a time.

```ghul
let first_primes = primes() |> take(10) |> list()
let factors = factorize(360)
```

### Function combinators - `Ghul.Functional`

Functions that build functions: composition with `>>` and `<<`, `curry` and `uncurry`, memoization with `memo` and `memo_rec`, and `retry`.

```ghul
let fib = memo_rec((fib, n: int) => if n < 2 then bigint(n) else fib(n - 1) + fib(n - 2) fi)
let shout = ((s: string) => s.to_upper()) >> (s => "{s}!")
```

### Threads - `Concurrency`

Threads on llvm and .NET; wasm runs one thread and does not have them. `start(body)` runs `body` on a new thread with an 8 MB stack and answers a `Thread[T]`, or a `Thread` for a body that answers nothing; `join()` waits for it and answers what the body answered, or throws what it threw. A thread can also be awaited from an asynchronous function: the function carries on once the thread finishes, on llvm on the thread that awaited it, and on .NET on a thread-pool thread, as .NET's own awaits do. On llvm, a thread waiting in `join()` or for a task runs its own queued task work while it waits. `Mutex` is a lock one thread holds at a time, and `hold(body)` runs `body` holding it. `AtomicInt`, `AtomicLong`, `AtomicBool` and `Atomic[T]` are values threads change without a mutex: each operation on one is indivisible, so no other thread sees it half done, and takes no lock. A program is responsible for how its threads share collections and other objects; the library makes its own hidden state safe to use from several threads.

```ghul
use Concurrency

let hits = AtomicInt(0)
let workers = [start(() => hits.increment()) for _ in 0..4]

for w in workers do
    w.join()
od

write_line("{hits.load()}")   // 4

answer() -> Concurrency.Future[int] is
    let result = await start(() => 6 * 7)
    return result
si

write_line("{answer().result}")   // 42
```

### Time limits and cancellation - `timeout`, `Scope`

`timeout(milliseconds, body)` runs an asynchronous `body` and cancels it if it hasn't ended in time. It returns a `Result`: the body's result, or `TimedOut`. If the body returns a `Result` that can hold an `IO.Error`, you get that `Result` itself, with `IO.Error.TIME_LIMIT` if the time ran out:

```ghul
use default
use Net

greeting() -> Concurrency.Future[Result[string?, IO.Error]] is
    let connection = use await Tcp.connect("localhost", 7000)!

    return await connection.receive_line()
si

write_line("{await Concurrency.timeout(5000, () => greeting())}")
```

To cancel something for another reason, such as a key that the user pressed, run it in a `Scope` with `scope.run(body)`, and call `scope.cancel()` from anywhere, including another thread. `run` then returns `Cancelled`.

- When a scope is cancelled or its time runs out, the body's current wait throws a `Concurrency.CancelledException`. `finally` clauses and `use` run as for any exception.
- If the body catches the exception and goes on, its next wait throws again. If it returns a value after that, you get that value.
- `timeout` and `run` complete only once the body has ended. A body that computes without waiting isn't interrupted. Call `await Concurrency.pause()` in a long computation so that it can be cancelled.
- You can nest limits and scopes. Cancelling the outer one also cancels the inner ones.
- Cancelling a `receive` or an `accept` doesn't lose anything that arrives: the next one gets it. A `send` that was cancelled can have sent part of its bytes, so close the connection.
- `Process.run(command)` kills the program and every program it started.
- To be able to cancel a wait for any other future, await `cancellable(future)`. The work behind the future goes on.
- `detach(future)` leaves the future in its scope. `detach(body)` starts `body` outside every scope.

### Results and optional values - `Result`, `MAYBE`

Both are in `Ghul`, imported with `use Ghul`. `Result[T, E]` is the outcome of an operation that produces a `T` or fails with an `E`: `OK` is its default variant, so `result?` asks whether it succeeded and `if let value: Result.OK = result` reads the value. `MAYBE[T]` is a value that may be absent, which `min`, `max` and other terminals return for an empty sequence.

```ghul
use Ghul

let parsed: Result[int, string] = Result.OK(42)
let succeeded = parsed?
let smallest = [3, 1, 2] |> min()
```

### Displaying values - `$`, `inspect`

How a value becomes text. `$(value)` writes it as string interpolation does: a sequence in brackets, a tuple in parentheses, a record as its type and members. `inspect`, in `Ghul`, does the same, with strings and characters inside the value quoted. A type that implements `Displayable` controls its own rendering.

```ghul
use Ghul

write_line("{$((1, "one"))} {inspect([1, 2])}")
```

### JSON - `Json`

A JSON value tree (`Json.Value`), `Json.parse` and `Json.write` to read and write text, and `Json.to_json` and `Json.from_json` to convert between a value tree and the public members of an ordinary object.

```ghul
let doc = Json.parse("[1, 2, 3]")
let text = Json.write(doc)
```

A number keeps all its digits. It is a `Json.Value.NUMBER`, which holds a `double`, unless a `double` would change it: `9007199254740993`, one past the last whole number a `double` can count to, is a `Json.Value.EXACT_NUMBER`, which holds the number's text. `Json.as_long`, `as_ulong`, `as_bigint` and, on .NET, `as_decimal` read either exactly, and `as_number` reads either as the nearest `double`.

`Json.to_json` writes an enum as its member's name, and `Json.from_json` reads one from its name or its number.

### Processes and the environment - `Process`, `Ghul.Environment`

`Process.run` runs a program and answers a future of a `Ghul.Result`: `OK` with the program's exit code and everything it wrote, whatever the exit code, or `ERROR` with an `IO.Error` saying why it could not start. `IO.Error` is the one failure type of `IO`, `Net` and `Process`, and each library area's failures implement `Ghul.Error`. `Ghul.Environment`, the type of an `entry` function's `env` parameter, is a live view of the process environment that can also end the process with `exit`.

A `Process.Command` says what to start: a program, its arguments, and optionally a directory, environment changes, and how each standard stream is connected. It is a value, and each of its methods answers a new command. `Process.start(command)` answers a running `Process.Child` whose `input` is an `IO.Sender` and whose `output` and `error` are `IO.Receiver`s, the same traits a `Net.Tcp.Connection` implements. `exited` completes with its exit status, `wait(milliseconds)` gives up after a time, and `kill`, `kill_tree` and disposing of it end it. `Process.run(command)` and `Process.run(command, input, timeout_milliseconds)` run a command to its end and collect what it wrote. `start` runs on .NET and on llvm, where it needs Linux 5.3 or later for `pidfd_open` and answers `IO.Error.UNSUPPORTED` on an older kernel; wasm answers `IO.Error.UNSUPPORTED` for now. On llvm, a started program has a process group of its own, so `kill_tree` reaches what it starts, and a Ctrl-C at the terminal doesn't reach it; and this program ignores `SIGPIPE` from its first `start` on, so a write to a program that has ended answers `IO.Error.BROKEN`.

```ghul
let child = use (await Process.start(Process.Command("sort", [])))!

await child.input.send_line("pear")!
await child.input.send_line("apple")!
await child.input.close_sending()!

write_line(await child.output.receive_all()!)
write_line("exit {await child.exited}")
```

```ghul
let result = await Process.run("git", ["--version"])

if let ran: Ghul.Result.OK = result then
    write_line("{ran.value.exit_code} {ran.value.output}")
elif let failed: Ghul.Result.ERROR = result then
    write_line(failed.error.message)
fi
```

`Process.next_signal(signal)` waits for a signal sent to the program: `INTERRUPT`, which Ctrl-C sends at a terminal, `TERMINATE` or `HANG_UP`. From the first call for a signal, that signal no longer ends the program. If one arrives while no call is waiting, the next call returns it straight away:

```ghul
use default
use Process.Signal

tick() -> Concurrency.Future is
    do
        write_line("working")
        await Concurrency.sleep(1000)
    od
si

Concurrency.detach(tick())

await Process.next_signal(Signal.INTERRUPT)!
write_line("stopping")
```

On wasm, you need Node 24 or later to handle signals, and a signal arrives only while the program is waiting for something. In a browser, `next_signal` returns `IO.Error.UNSUPPORTED`. To send a signal to your own program, get its process number from `Process.id()`.

`Process.processor_time()` is the processor time the program has used so far, over all its threads. Subtract two readings to time a piece of work without counting the time the program spent waiting.

### Keyboard - `IO.Keyboard`

`IO.Keyboard` reads the keyboard a key at a time, without waiting for Enter and without showing what is typed. `Keyboard.read()` waits for a key, `Keyboard.read(wait_ms)` gives up after a time, and `Keyboard.available` is whether a read would return at once. Each gives an `IO.Key`: a `KeyCode`, the character typed, and whether Shift, Control and Alt were held. If standard input isn't a terminal, the keys come from the text it holds, so you can test a program that reads keys by piping them in:

```ghul
use default
use IO.Keyboard
use IO.KeyCode

while let key = Keyboard.read() do
    case key.code
    when KeyCode.UP then write_line("up")
    when KeyCode.DOWN then write_line("down")
    when KeyCode.ESCAPE then break
    else write_line("{key.character}")
    esac
od
```

The terminal goes back to normal when the program ends.

To read the mouse as well, call `Mouse.start()` and read with `Keyboard.read_input()`, which gives an `IO.Input`: a `KEY` or a `MOUSE`. A `MOUSE` has an `IO.MouseEvent`, which holds what the user did, the button, and the row and column of the character under the pointer. Rows and columns count from 0:

```ghul
use default
use IO.Input
use IO.Keyboard
use IO.KeyCode
use IO.Mouse

if !Mouse.start() then write_line("this terminal can't report the mouse") fi

try
    while let input = Keyboard.read_input() do
        case input
        when pressed: Input.KEY then
            if pressed.key.code == KeyCode.ESCAPE then break fi
        when mouse: Input.MOUSE then
            write_line("{mouse.event.action} at row {mouse.event.row}, column {mouse.event.column}")
        esac
    od
finally
    Mouse.stop()
yrt
```

To get a `MOVE` each time the pointer moves to another character without a button held, call `Mouse.start(true)` instead.

`Keyboard.read()` skips what the mouse does. Call `Mouse.stop()` before your program ends, or the terminal keeps sending reports to the shell. Until then, hold Shift to select text with the terminal's own selection. `Mouse.start()` returns false if the terminal can't report the mouse, for example if the output is redirected or the program runs in a browser. On .NET it always returns false, because .NET's console reads the reports as keys. Use the native target, or wasm with Node, to read the mouse.

### POSIX descriptors - `IO.Posix`

`IO.Posix.Descriptor` reads and writes a POSIX descriptor through `IO.Receiver` and `IO.Sender` without blocking the thread: a pipe, a FIFO, a terminal or a socket. `Posix.open(path, access)` opens a path, usually a FIFO made with `Posix.make_fifo`; `Posix.adopt(number)` takes a number the caller opened and closes it on dispose; `Posix.borrow(number)` and `standard_input`, `standard_output` and `standard_error` leave it open. The flags of a descriptor this program didn't open are never changed: on llvm, a pipe, FIFO or terminal is reopened through `/proc/self/fd` to get a non-blocking description of its own, and a socket is read and written with `MSG_DONTWAIT`. A regular file is accepted, and each operation on it completes on the calling thread. It runs on llvm and on .NET under Linux and macOS, where each operation waits on a thread-pool thread; Windows and wasm answer `IO.Error.UNSUPPORTED`. A write to a pipe whose reader has gone answers `IO.Error.BROKEN`, because from the first descriptor on this program ignores `SIGPIPE`.

```ghul
let requests = use (await IO.Posix.open("/run/app/requests", IO.Posix.Access.READ))!

while let line = await requests.receive_line()! do
    write_line("request: {line}")
od
```

### MSBuild targets

The targets a `.ghulproj` needs to build a ghūl library or executable, described under [building a library or an executable](#building-a-library-or-an-executable) below.

## Building a library or an executable

The targets follow the standard `OutputType` property:

- `Library` (the .NET SDK's default when the project does not set one) builds a
  library. It needs no `entry()` function.
- `Exe` or `WinExe` builds an executable, which needs an `entry()` function.

Other values are rejected. To choose directly, regardless of `OutputType`, set
`GhulLibrary` to `true` or `false`.

```xml
<PropertyGroup>
  <OutputType>Library</OutputType>
</PropertyGroup>
```

## Repository layout

This repository holds two source trees. `ghul-runtime/` is the runtime library
itself, built on .NET as the `ghul.runtime` package by `ghul-runtime.ghulproj`.
`ghul-core/` is the core tree, which supplies on the wasm and llvm targets
the types .NET supplies on the other; it is not compiled on .NET. The two
trees are one library: the manifest at the repository's root, the only one,
names both trees' sources as `ghul-runtime`, which a version, tag or path
dependency resolves to. The .NET package is unaffected - `ghul-runtime.ghulproj` globs only the
runtime tree's sources.

## The WebAssembly target

Under `--target wasm` the runtime is compiled from source together with
ghul-core: both trees' `src/**/*.ghul` are compiled whole. A file whose
declarations belong to one target only carries `@@IF.dotnet()` or
`@@IF.source_core()` on its first line — the former compiles only into the
.NET assembly, the latter only on a target whose core library is compiled
from source, WebAssembly and LLVM. Within a file compiled everywhere,
`@IF.dotnet()` and `@IF.source_core()` mark the individual declarations that
belong to one target only. `ghul-runtime/src`'s files that declare types
ghul-core also declares carry the file-level form. What is not yet
available on the wasm target is tracked on
[ghul-lang/ghul#3319](https://github.com/ghul-lang/ghul/issues/3319).

`wasm-tests/` holds programs that build for the wasm target from this
checkout's sources and run under Node, each a ghul-cli project whose
`run.expected` is what the same program prints on .NET. Run them with
`dotnet ghul-test wasm-tests`, and the ones that also build as native
executables with `dotnet ghul-test --config llvm wasm-tests`. A test's manifest
lists the targets it passes on; the gaps that keep the rest off llvm are
tracked on [ghul-lang/ghul#3460](https://github.com/ghul-lang/ghul/issues/3460).

`native-aot-tests/` renders values with `$` under the JIT and published with
Native AOT, where rendering cannot rely on reflection, and checks that both
print its `run.expected`. See its README for how to run it.

## Issues

[View open issues](https://github.com/ghul-lang/ghul/issues?q=is%3Aopen+is%3Aissue+label%3Aghul-runtime) or [raise a new one](https://github.com/ghul-lang/ghul/issues/new?labels=ghul-runtime).
