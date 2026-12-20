# Binary Size Report (`dvisiotui`)

Measured on x86-64 Linux with `ldc2 1.42.0` (DMD v2.112.1, LLVM 21.1.8) against the built binaries in this repository (`progress` at 2,101,824 bytes / 2,052.6 KiB, `ui_preview` at 3,112,056 bytes / 3,039.1 KiB).

## Summary

The multi-megabyte binary sizes are **almost entirely D and LDC/DUB build specifics**, not 64-bit ELF alignment or architecture overhead.

Baseline comparison on the same machine and compiler:

| Binary | Build flags | Size |
|---|---|---:|
| Empty 64-bit ELF (`extern(C) int main()`) | `ldc2 -betterC -Os -L-s` | **13.9 KiB** (14,272 B) |
| Empty D `void main() {}` (shared stdlib) | `ldc2 -Os -release -L-s --link-defaultlib-shared` | **14.1 KiB** (14,440 B) |
| Empty D `void main() {}` (static stdlib, stripped) | `ldc2 -Os -release -L-s` | **423.1 KiB** (433,280 B) |
| Empty D `void main() {}` (static stdlib, default) | `ldc2` | **627.2 KiB** (642,264 B) |
| `progress` (current `dub` default debug build) | `dub build` | **2,052.6 KiB** (2,101,824 B) |

---

## 1. ELF Section Breakdown (`./progress`)

Total size: **2,101,824 bytes (2,052.6 KiB)** (`ELF 64-bit LSB pie executable, x86-64, dynamically linked, with debug_info, not stripped`).

| Section group | Bytes | Share | Purpose |
|---|---:|---:|---|
| DWARF debug info (`.debug_*`) | 530,815 | 25.3% | Debug info from default `dub` debug builds |
| Machine code (`.text`, `.plt`, `.init`, `.fini`) | 526,736 | 25.1% | Executable instructions |
| Symbol & string tables (`.symtab`, `.strtab`, `.shstrtab`) | 433,351 | 20.6% | Unstripped symbols (`.strtab` alone is 303 KiB due to long mangled D template names) |
| Read-only data (`.rodata`) | 178,600 | 8.5% | String literals, lookup tables, constants |
| PIE relocations (`.rela.dyn`, `.rela.plt`) | 161,208 | 7.7% | 64-bit PIE relocation entries (24 B each) for static pointers (vtables, `TypeInfo`, `ModuleInfo`, static data) |
| Unwind / exception tables (`.eh_frame*`, `.gcc_except_table`) | 133,772 | 6.4% | Stack unwinding & D exception handling metadata |
| Data / RTTI / vtables / `ModuleInfo` (`.data*`, `__minfo`, `.got`, `.dynamic`, `.init_array`, `.fini_array`, `.tdata`) | 121,876 | 5.8% | Vtables, `TypeInfo`/`ClassInfo`, `.init` blobs, D module registry |
| ELF alignment / padding & headers | 8,566 | 0.4% | Actual 64-bit ELF/page alignment overhead |
| Other ELF metadata (`.dynsym`, `.dynstr`, notes, etc.) | 6,900 | 0.3% | Dynamic linking metadata |

### Key takeaways from section layout
- **45.9% (~964 KiB)** of the current on-disk binaries is simply debug info (`.debug_*`) and unstripped symbol tables (`.symtab`/`.strtab`) from default `dub` debug builds.
- **64-bit alignment/padding is negligible (0.4%, ~8.5 KiB).**
- The main 64-bit/PIE multiplier is `.rela.dyn` (7.7%, 161 KiB): each PIE relocation on x86-64 is 24 bytes, and D's pointer-heavy runtime tables (vtables, `TypeInfo`, `ModuleInfo`) generate many relocations.

---

## 2. Symbol Breakdown (`./progress`)

Grouped defined symbol sizes (code + data):

| Component | Total | Code | Data |
|---|---:|---:|---:|
| `druntime` (`core.*` + `rt.*`) | 174,978 B | 148,235 B | 26,743 B |
| `Phobos` (`std.*`, all modules combined) | 194,124 B | — | — |
| `dvisiotui` (library code) | 110,488 B | 92,399 B | 18,089 B |
| Other / C runtime / bundled C `zlib` | 90,281 B | 69,472 B | 20,809 B |
| `TypeInfo` / RTTI | 64,771 B | 23,888 B | 40,883 B |
| `ModuleInfo` / `ClassInfo` / vtables / `.init` | 10,949 B | 2,537 B | 8,412 B |

Notable Phobos modules present in `./progress`:

| Module | Total | Code | Data |
|---|---:|---:|---:|
| `std.format` | 85,701 B | 85,249 B | 452 B |
| `std.socket` *(unused)* | 17,367 B | 10,186 B | 7,181 B |
| `std.concurrency` *(unused)* | 9,476 B | 5,143 B | 4,333 B |
| `std.encoding` *(unused)* | 9,370 B | 5,690 B | 3,680 B |
| `std.conv` | 9,303 B | 8,631 B | 672 B |
| `std.datetime` *(unused)* | 8,725 B | 6,315 B | 2,410 B |
| `std.utf` | 8,426 B | 8,042 B | 384 B |
| `std.array` | 7,496 B | 7,488 B | 8 B |
| `std.logger` *(unused)* | 5,905 B | 3,319 B | 2,586 B |
| `std.stdio` | 4,268 B | 3,872 B | 396 B |
| `std.algorithm` | 4,164 B | 4,124 B | 40 B |
| `std.zlib` *(unused)* | 3,118 B | 2,029 B | 1,089 B |
| `std.parallelism` *(unused)* | 3,116 B | 1,960 B | 1,156 B |

Largest individual symbols in `./progress`:
1. `inflate` — 10,624 B (bundled C `zlib`)
2. `crc_braid_table` — 8,192 B (bundled C `zlib`)
3. `core.internal.gc.impl.conservative.gc.binbase` — 7,680 B (D GC)
4. `dvisiotui.ui.widgets.textarea.TextArea.handle` — 6,490 B (unused widget in `progress`)
5. `std.format.spec.FormatSpec!(char).FormatSpec.fillUp()` — 6,390 B
6. `std.format.internal.write.formatValueImplUlong!(...)` — 5,765 B
7. `dvisiotui.theme.builtin.turboVision()` — 5,277 B
8. `dvisiotui.backend.ansi.AnsiBackend.__init` — 4,181 B
9. `std.format.internal.write.writeAligned!(...)` — 5 separate instantiations at 3,598 B each (~18 KiB combined)
10. `deflate` — 3,534 B (bundled C `zlib`)

---

## 3. Root Causes (Why Release/Stripped Binaries Are Still ~1.0–1.4 MiB)

### 1. Static linking of `druntime` and `Phobos` by default
`ldc2` links `-lphobos2-ldc -ldruntime-ldc` statically (`ldd ./progress` shows only `libc.so.6`, `libm.so.6`, and `libgcc_s.so.1`). Every executable embeds the D runtime: conservative garbage collector, threading/fibers, exception unwinding, `core.demangle` (for stack traces), array/associative-array helpers, and module initialization.

### 2. Why unused Phobos modules are still linked in (three-way collision)
Nothing in `source/` or `examples/progress.d` imports `std.net.curl`, `std.socket`, `std.concurrency`, `std.parallelism`, `std.encoding`, `std.logger`, or `std.zlib`, yet all of them (plus C `zlib`) are linked into `./progress`. This happens due to three mechanisms interacting:

1. **Precompiled Phobos `.o` files hold cross-module template instantiations for unrelated modules.**
   When LDC builds `libphobos2-ldc.a`, multiple Phobos modules are compiled together. Under D's template-emission rules, template instantiations are emitted into the `.o` file of the module that *defines* the template rather than the module that *uses* it. Inspecting `libphobos2-ldc.a` with `nm` shows this baked directly into core Phobos objects:
   - `exception.o` (`std.exception`) contains template instantiations on behalf of `std.zip` and `std.net.curl` (e.g., `doesPointTo!(ArchiveMember[])`, `doesPointTo!(string, HTTP.Impl)`), leaving **68 undefined (`U`) references** to `std.zip.ZipException`, `std.net.curl.CurlException`, `CurlTimeoutException`, etc.
   - `typecons.o` (`std.typecons`) contains `RefCounted!(std.net.curl.HTTP.Impl)` and `RefCounted!(FTP.Impl)`, leaving **81 undefined (`U`) references** to `std.net.curl.HTTP.Impl.__dtor`, `FTP.Impl.__dtor`, `SMTP.Impl.__dtor`, etc.
   - `curl.o` is also the **very first archive member** of `libphobos2-ldc.a` and contains weak instantiations of common druntime array templates (`_d_arrayappendT`, `_d_arraysetlengthT`), so any undefined reference to those templates against `libphobos2-ldc.a` resolves directly into `curl.o`.

2. **Static archive extraction happens at `.o`-file granularity *before* `--gc-sections`.**
   Using almost any core Phobos module (`std.conv`, `std.format`, `std.file`, `std.stdio`, etc.) pulls `exception.o` and `typecons.o` out of `libphobos2-ldc.a` (or resolves an array template against `curl.o`). Extracting an archive member introduces **all** of its undefined (`U`) symbols into the link—even those in dead template sections unreachable from `main()`—so `ld` immediately pulls in `zip.o` (→ `zlib.o` → C `zlib`: `inflate.c.o`, `deflate.c.o`, `crc32.c.o`, …) and `curl.o` (→ `socket.o`, `concurrency.o`, `parallelism.o`, `encoding.o`, `logger`, …).

3. **`--gc-sections` cannot discard those modules afterwards because `__minfo` carries `SHF_GNU_RETAIN`.**
   LDC already enables `-Wl,--gc-sections` by default and `libphobos2-ldc.a` is compiled with per-function sections (`2,186` `.text.*` sections in `curl.o`). In C/C++, `--gc-sections` would discard unreachable `.o` members pulled in by dead references. In D, however, every module `.o` file emits an 8-byte pointer in `__minfo` referencing its `ModuleInfo` (used by druntime at startup to run `static this()` / `shared static this()` constructors and detect circular imports), marked with the ELF `SHF_GNU_RETAIN` (`R`) flag:
   ```text
   [4193] __minfo   PROGBITS   ...  Flags: WAR   (Write, Alloc, Retain)
   ```
   `SHF_GNU_RETAIN` forces `ld --gc-sections` to keep `__minfo` as a permanent root. Once `curl.o`, `zip.o`, `zlib.o`, `socket.o`, `parallelism.o`, `concurrency.o`, `encoding.o`, and `logger` are extracted in step 2, their `__minfo` roots keep their `ModuleInfo`, static constructors/destructors, `ClassInfo`, vtables, and referenced C `zlib` routines alive.

**Why compiler/linker workarounds don't prevent this:** Because those cross-module references are already baked into the precompiled `.o` files inside `libphobos2-ldc.a`, testing `--allinst`, `--linkonce-templates`, and reordering `-defaultlib=druntime-ldc,phobos2-ldc,druntime-ldc` all still pull in the same unused Phobos modules (staying at ~1,003–1,007 KiB stripped). Avoiding them requires either linking Phobos dynamically (`--link-defaultlib-shared`) or rebuilding Phobos with isolated per-module compilation (or using `-betterC` without Phobos).

### 3. Template monomorphization bloat
Heavy generic Phobos modules—especially `std.format` (~86 KiB in `progress`)—instantiate separate copies of formatting routines for every combination of output sink and argument type.

### 4. D runtime metadata
Classes, structs, and modules emit `TypeInfo`, `ClassInfo`, `ModuleInfo`, vtables, `.init` initializers, and exception unwind tables, which contribute directly (~76 KiB of RTTI/ModuleInfo symbols + 134 KiB of `.eh_frame*`) and indirectly via `.rela.dyn`.

### 5. Whole-library compilation per executable in `dub.sdl`
Each executable configuration in `dub.sdl` compiles all of `source/` into the target executable. Unused library modules (e.g., `TextArea`, `ui/json.d` with `std.json`/`std.file`, `dialogs.d`) remain pinned by their `__minfo` entries.

---

## 4. Measured Size Reductions (`examples/progress.d`)

| `ldc2` flags | Size (bytes) | Size (KiB) |
|---|---:|---:|
| Current on disk (`dub` default debug, static Phobos) | 2,101,824 | **2,052.6 KiB** |
| `-O2 -release` (static Phobos) | 1,430,944 | **1,397.4 KiB** |
| `-O2 -release --function-sections --data-sections -L--gc-sections` | 1,430,944 | **1,397.4 KiB** |
| `-Os -release --function-sections --data-sections -L--gc-sections -L-s` (static, stripped) | 1,031,232 | **1,007.1 KiB** |
| `-Os -release --allinst -L-s` (static, stripped) | 1,031,232 | **1,007.1 KiB** |
| `-Os -release --linkonce-templates -L-s` (static, stripped) | 1,027,136 | **1,003.1 KiB** |
| `-Os -release -defaultlib=druntime-ldc,phobos2-ldc,druntime-ldc -L-s` (static, stripped) | 1,031,288 | **1,007.1 KiB** |
| `-Os -release --flto=thin --function-sections --data-sections -L--gc-sections -L-s` (static, stripped, thin LTO) | 1,031,232 | **1,007.1 KiB** |
| `-O2 -release --link-defaultlib-shared` | 611,328 | **597.0 KiB** |
| `-Os -release --function-sections --data-sections -L--gc-sections -L-s --link-defaultlib-shared` (shared, stripped) | 412,096 | **402.4 KiB** |

*(Note: `--gc-sections` alone shows no change over default `-O2 -release` because LDC already passes `-Wl,--gc-sections` by default.)*

---

## 5. Practical Options to Reduce Binary Size

1. **Release + strip (`dub build -b release` + `strip` or `-L-s`)**: Immediately cuts size in half (~2.05 MiB → ~1.0 MiB) by removing `.debug_*`, `.symtab`, and `.strtab`.
2. **Dynamic druntime/Phobos (`--link-defaultlib-shared`)**: Drops `progress` to **~402 KiB** (stripped) by linking `libdruntime-ldc-shared.so` and `libphobos2-ldc-shared.so` dynamically—which also avoids the static-archive `curl.o` / `zlib` pull-in. Note that deployed machines then need LDC's shared runtime libraries available via `RPATH` or system paths.
3. **Trim optional library modules**: `dvisiotui` itself accounts for ~110 KiB of symbols across all widgets, themes, dialogs, and JSON loader; separating optional subsystems (such as `ui/json.d`) into subpackages would avoid pulling `std.json` and unused widgets into simpler apps.
