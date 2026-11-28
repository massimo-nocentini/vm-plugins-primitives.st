# vm-plugins-primitives.st

The Smalltalk side of two plugins of the Pharo VM (Pharo 12 to 15):

- the **UtilsPlugin**: five small features in C, each with a Smalltalk twin that answers the same bits when the VM has no plugin;
- the **CairoPlugin**: Athens drawing through cairo with named primitives instead of the callouts of the FFI, opt-in (see [CairoPlugin](#cairoplugin));
- **overrides** of methods of Pharo that make them use primitives the VM already has (TimSortPlugin, SimdUTFPlugin, MD5Plugin, Matrix2x3Plugin, ZipPlugin, and the UtilsPlugin's printing and reading of numbers), and a reading of the sources files that keeps its buffer, opt-in (see [Overrides](#overrides)).

```smalltalk
Metacello new
	baseline: 'VMPluginsPrimitives';
	repository: 'github://massimo-nocentini/vm-plugins-primitives.st:master/src';
	load
```

The groups are `Core` (the package `VM-Plugins-Primitives`), `Tests` (`VM-Plugins-Primitives-Tests`) and `default` (both). The CairoPlugin's groups, `Cairo`, `CairoTests` and `CairoBenchmarks`, and the groups of the overrides, `Overrides` and `OverridesTests`, are in no other group: they load only when named.

The plugin is built by [massimo-nocentini/pharo-vm](https://github.com/massimo-nocentini/pharo-vm), in `plugins/UtilsPlugin`, where this repository is the submodule `plugins/UtilsPlugin/vm-plugins-primitives.st`. Its `docs/UtilsPlugin.md` is the contract: the semantics, the primitives, the tests and the speed.

## What it gives

```smalltalk
"The fused multiply-add: x * y + z rounded once (C's fma)"
(1.0 + (2 raisedTo: -52)) times: 1.0 - (2 raisedTo: -53) plus: -1.0.	"2^-53 - 2^-105, not 0"

"Strings split by delimiters: the runs of non-delimiters, or every field"
' a  b ' strtok: ' ' inclusive: false.		"#('a' 'b')"
'a,,b,' strtok: ',' inclusive: true.		"#('a' '' 'b'): an empty last field is dropped"
'one
two

three' linesIncludeEmptySubstrings: true.		"#('one' 'two' '' 'three'), as #lines"

"Points of a Bezier curve (de Casteljau)"
{ 0 @ 0. 1 @ 2. 2 @ 0 } bezierPointsAt: (0 to: 1 by: 0.25).
{ 0 @ 0. 10 @ 20 } bezierPointAt: 0.5.		"5.0 @ 10.0"

"Knuth's lagged Fibonacci generator (TAOCP 3.6), a Random"
(KnuthRandom seed: 310952) next: 3.
(1 to: 10) asArray shuffleBy: KnuthRandom new.

"Vigna's SplitMix64: 64-bit outputs, each value once per period of 2^64, a Random"
(SplitMix64 seed: 0) nextInteger64.		"16rE220A8397B1DCDAF"
(SplitMix64 seed: 1234567) nextIntegers64: 4.	"a DoubleWordArray, to seed another generator"
SplitMix64 new next.				"a Float in [0, 1), from the top 53 bits"
```

Each method:

- **tries the plugin first.** On a VM without it, or when a primitive does not take the arguments, it answers through `UtilsPluginSmalltalk`, the Smalltalk twin of the primitives, with the same result bit for bit (NaN payloads aside), or signals the error.
- **`UtilsPlugin isAvailable`** tells whether the VM has the plugin.
- **`UtilsPlugin pluginHidden: true`** makes everything take the Smalltalk way (the tests run both ways with it).

## CairoPlugin

The CairoPlugin of [massimo-nocentini/pharo-vm](https://github.com/massimo-nocentini/pharo-vm) (`plugins/CairoPlugin`, whose `docs/CairoPlugin.md` is the contract) lets Athens-Cairo draw through cairo without the FFI's callouts, on the same libcairo the FFI loads (or, on the WebAssembly VMs, the same cairo of the VM). The pixels, the cairo state and the answers are those of the FFI.

```smalltalk
Metacello new
	baseline: 'VMPluginsPrimitives';
	repository: 'github://massimo-nocentini/vm-plugins-primitives.st:master/src';
	load: #( 'Cairo' )
```

Loading `VM-Plugins-Primitives-Cairo` on a VM with the plugin binds it and installs its three groups, which patch the hot methods of Athens-Cairo at run time:

- `#basic`: one primitive per FFI callout (`newPath`, `moveToX:Y:`, `fill`, the matrices, the text metrics, `textPath:`…);
- `#shape`: `AthensCairoCanvas>>draw` of a Rectangle or an AthensCairoPath, filled with a Color or stroked, in one primitive;
- `#text`: a whole `drawString:` in one primitive, for ByteString, ByteSymbol, WideString and WideSymbol (UTF-8 by simdutf, in the plugin).

```smalltalk
CairoPlugin info.			"#(1 'CairoPlugin 1.0' 'native' 11806 'loader' nil #()), or nil without the plugin"
CairoPlugin installedGroups.		"#(#basic #shape #text)"
CairoPlugin uninstall.			"Athens as it was, the FFI everywhere"
CairoPlugin install: #( #basic ).	"only the one-for-one primitives"
CairoPlugin verify.			"#(): the patches are consistent"
CairoPlugin counters.			"the cairo calls made by the plugin, by function"
```

- **Each patch keeps the original** under `ffi<Selector>` (`ffiNewPath`, `ffiDraw`…) and falls back to it when its primitive fails, so Athens draws the same with or without the plugin. `uninstall` puts back uFFI's own methods at once, and removes the copies and the added methods once no process (a drawing preempted inside a patch) runs a patch of theirs.
- **Quiet:** the patches are installed with the system announcements suspended. Athens-Cairo is not marked modified and Epicea logs nothing. Uninstall before committing Athens-Cairo from such an image.
- **Sessions:** at each start of the image the plugin is bound again and the wanted groups installed; on a VM without the plugin they are uninstalled and stay wanted, so a later start with the plugin installs them again. Without the plugin nothing is ever installed: Athens keeps its FFI.
- **Guards:** a patch is installed only on the Athens source it was written for (Pharo 12 to 15), by a hash of each method it replaces or replicates; `verify` and each start check them again and uninstall what no longer matches (still wanted).
- **Upgrades:** loading a newer version of the package replaces the patches the older one installed (the baseline's post-load, and `install` at each start); `verify` reports a stale one.
- `VM-Plugins-Primitives-Cairo-Tests` (group `CairoTests`) checks the pixels, the cairo state, the answers and the calls of every group against the FFI, the failures of every primitive, the installer and the sessions: 51 tests: with the plugin, on Pharo 12 to 15 and on the WebAssembly VM, 48 pass and 3 (those of a VM without it) do not apply; without it 23 pass and the others skip, saying why.
- `VM-Plugins-Primitives-Cairo-Benchmarks` (group `CairoBenchmarks`, `CairoPluginBenchmark`) measures the FFI against the groups, in one image, the modes interleaved; pharo-vm's `plugins/CairoPlugin/bench/run-bench.sh <vm-dir> <image.zip> [--wasm | --wasm-web]` loads the three groups and runs it, and `summarize.py` makes the tables.
- **Speed** (FFI time / plugin time with every group installed, the geometric mean over the scenes of the benchmark): 1.55x on Cog (from 1.05x for a Roassal graph, where rasterizing dominates, to 3.9x for `drawString:`; single calls 1.8 to 3.9x faster) and 2.8x on the WebAssembly VMs (1.4 to 1.9x for Roassal, 8.5 to 11x for `drawString:`). The display of a surface in a Morph (`asForm`) stays on the FFI: about 2% of a frame. The tables are in pharo-vm's `docs/CairoPlugin.md`.

## Overrides

The package `VM-Plugins-Primitives-Overrides` (group `Overrides`; its tests `OverridesTests`) replaces thirty-four methods of Pharo with versions that try a primitive of the VM of [massimo-nocentini/pharo-vm](https://github.com/massimo-nocentini/pharo-vm) first, or, for the regex matcher and the reading of sources, a faster algorithm with the same answers. The methods it replaces are the same in Pharo 12, 13, 14 and 15. The group also loads two methods whose code differs: the loop of `ChunkReadStream`, `#basicNextChunk` in Pharo 12 and 13, `#next` in Pharo 14 and later, and `readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` of `SourceFileArray` (Pharo 12 and 13) or `FilesSourcesManager` (Pharo 14 and later), in the packages `VM-Plugins-Primitives-Overrides-Pharo12` (Pharo 12 and 13) and `VM-Plugins-Primitives-Overrides-Pharo14` (Pharo 14 and later); Metacello loads the one of the image's version.

The group loads `VM-Plugins-Primitives-Overrides-Support` first: `VMPrimitiveOverrides` and the new methods that the overrides send. Each override then works as soon as it is compiled, which matters because the compiler itself prints integers and sorts.

```smalltalk
Metacello new
	baseline: 'VMPluginsPrimitives';
	repository: 'github://massimo-nocentini/vm-plugins-primitives.st:master/src';
	load: #( 'Overrides' )
```

| Method | What it does now |
|---|---|
| `SequenceableCollection>>#sort`, `#sorted`, `OrderedCollection>>#sort` | An `Array` or `OrderedCollection` of numbers or of strings is sorted by the TimSortPlugin (`primitiveSortObjects`). |
| `SortedCollection>>#reSort` | The same, for a SortedCollection without a sort block (`asSortedCollection`, `as: SortedCollection`, `addAll:`). |
| `ZnBase64Encoder>>#encode:`, `#decode:` | Encoding and decoding go through the SimdUTFPlugin when the configuration and the input are ones SimdUTF answers exactly as Zinc does (this covers `base64Encoded` and `base64Decoded`). |
| `MD5>>#initialize` | Copies its literal state. Pharo's literal is read-only and shared, and with an MD5Plugin every hash fails. |
| `SmallInteger>>#printStringBase:` (behind `printString`), `#printOn:base:length:padded:` (behind `printOn:`, `printPaddedWith:to:` and the printing of LargeIntegers), `#printStringBase:nDigits:` | The UtilsPlugin writes the characters (`primitive_printinteger`, version 1.2 of the plugin). Without it, Pharo's code runs; there, `printStringBase:nDigits:` stores the digits with `at:put:`, because Pharo's `byteAt:put:` of a Character fails its primitive for every digit. |
| `Float>>#printOn:base:` (behind `printOn:` and `displayString`), `Number>>#printStringBase:` (behind `printString` of Floats), `Float>>#absPrintExactlyOn:base:` (behind `storeOn:`) | In base 10, with the exact policy of `FloatPrintPolicy` (the default), the UtilsPlugin writes the Float (`primitive_printfloat`, version 1.3): the shortest digits that read back as the Float, chosen as Pharo's Burger-Dybvig method chooses them (a tie rounds up), and Pharo's layout (`0.001`, `123.0`, `1.0e-5`, `-0.0`). Infinities, NaNs, other bases and other policies run Pharo's code. |
| `NumberParser>>#nextNumber` (behind the literals of the compiler and `NumberParser parse:`), `#nextIntegerBase:`, `#nextIntegerBase:ifFail:`, `Number class>>#readFrom:` (behind `String>>#asNumber` and `Float readFrom:`), `#readFrom:ifFail:`, `Integer class>>#readFrom:base:` (behind `Integer readFrom:`), `#readFrom:ifFail:` | From a ByteString or a `ReadStream` on one, the UtilsPlugin reads decimal SmallIntegers and Floats (`primitive_parsenumber`, version 1.3), correctly rounded, and leaves the stream where Pharo's code would. It refuses, and Pharo's code reads, radixes (`16rFF`), scales (`1.5s2`), `_` separators (read by Pharo 13 to 15, not by 12), negative exponents without a fraction (`1e-5`), Integers beyond SmallInteger, subnormal and out-of-range Floats, and the decimals too close to a tie of two Floats. |
| `FastInflateStream>>#decompressBlock:with:`, `CRC class>>#update:from:to:in:`, `Adler32 class>>#update:from:to:in:`, `ZipWriteStream>>#deflateBlock:chainLength:goodMatch:`, `DeflateStream>>#updateHashTable:delta:`, `ZipEncoder>>#privateSendBlock:with:with:with:` | Each names its primitive of the ZipPlugin again, before Pharo's own code (gzip, zlib, zip archives, PNG, `.mcz`). Pharo 12 to 14 have these pragmas already, and their methods are the same. Pharo 15 removed the pragmas and the method of `ZipWriteStream`, whose override sends `super`. The plugin is built into pharo-vm's WebAssembly VMs, and natively only with `FEATURE_PLUGIN_ZIP=ON`. |
| `ChunkReadStream>>#next` (Pharo 14 and later), `#basicNextChunk` (Pharo 12 and 13) | Behind `sourceCode` and the reading of `.st` files and `.changes`: when the stream is a `SourceFile` or a `ZnCharacterReadStream` reading UTF-8 through a `ZnBufferedReadStream`, and the chunk lies in the buffer, `primitiveIndexOfAsciiInString` (MiscPrimitivePlugin) finds its `!` and the SimdUTFPlugin decodes it in one call. |
| `SourceFileArray>>#readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` (Pharo 12 and 13), `FilesSourcesManager>>#readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` (Pharo 14 and later) | Behind `sourceCode`, `timeStamp` and the definitions of Epicea: the 64 KB buffer of the read-only copy of the `.sources` or `.changes` file is kept, where Pharo discarded it before every read; a read in the buffer no longer seeks and refills it. No primitive is involved. |
| `SourceFile>>#getPreambleAt:` | Behind `timeStamp`: the last `!` before the position is looked for in the buffer, filled at most once for each 512 bytes back, where Pharo's loop moved back one byte at a time and refilled the buffer at every step. The same bytes are decoded by the same encoder, also when no `!` comes before the position (Pharo's loop then reads from the second byte of the file). |
| `MatrixTransform2x3>>#isPureTranslation` | Its Smalltalk code compares the cells that the Matrix2x3Plugin compares. Pharo's swaps `a21` and `a22`, so without the plugin even the identity is not a translation. |
| `RxmBranch>>#matchAgainst:`, `RxmPredicate>>#matchAgainst:`, `RxmSubstring>>#matchAgainst:`, `RxmLookahaed>>#matchAgainst:`, `RxMatcher>>#searchStream:`, `#proceedSearchingStream:` | No primitive. Behind `asRegex`, `matchesRegex:`, `search:`, `matchesIn:`, `matchingRangesIn:`, `copyWithRegex:...` and Microdown's inline parser. Pharo's matcher copies all its markers (`currentState`, an Array of OrderedCollections) for every character and every branch it tries, in case it has to go back. Every link is entered with the markers empty and leaves them empty when it fails, so the overrides keep the stream position only. A branch takes the markers of its first match (`takeMarkers`) before it tries the alternative, and gives them back (`putMarkers:`) when it keeps the first match; it moves their OrderedCollections, without copying the positions in them, so a group repeated over a long text costs the same at each repetition. A search keeps the empty markers of a failed position for the next one (`tryMatchAgain`). After 16 positions, with more to try, a search replaces the block that Pharo's `RxMatchOptimizer>>#prefixTester` made for several leading characters below 256 with one that looks them up in a map of 256 bytes (`RxMatchOptimizer>>#usePrefixMap`); building a matcher and matching (`matches:`, `matchesRegex:`) run Pharo's code only. The map holds Characters only (by their class: a FileReference of a character device answers true to `isCharacter`); other elements are looked up as Pharo does. |

- **The same answers.** Each override runs Pharo's code, unchanged, when the VM has no such plugin, when the primitive fails, or when the input is one the primitive might answer differently. In those cases you get Pharo's own result or error.
  - The sorts are stable, as Pharo's merge sort is.
  - One difference: `reSort` keeps equal but not identical elements (`1` and `1.0`) in their order, where Pharo's quicksort may swap them.
  - A chunk is read from the buffer only when the chunk and the byte after its `!` are in it, its bytes are valid UTF-8, and no U+FEFF is in it or right after a `!`: `ZnUTF8Encoder` skips every U+FEFF, even when it peeks for a doubled `!`. The stream is then left as Pharo's loop leaves it, with the next character peeked.
  - The buffer of a read-only copy of the sources is kept because its bytes are still the file's: the sources managers never write the `.sources` file, and write the `.changes` file only at its end. Before a read that starts in the buffer, the file stream under it is set again to its own position, which clears libc's end-of-file flag (a read outside the buffer seeks anyway): without that, a read past a buffer that ended at the end of the file stops there, even after the file has grown (`BinaryFileStream>>#atEnd` asks `feof`).
  - Base64 decoding takes the fast path only for characters of the alphabet, with white space only between quads and padding only at the end, because Zinc skips white space only between quads and SimdUTF anywhere.
  - The regex overrides give the same matches, subexpressions, marker positions and errors as Pharo's matcher. They rely on how Pharo's links behave (a link that fails leaves the markers as it found them, and nothing reads the markers during a match); they do not check this at run time. They send a stream the same `next`, `peek`, `atEnd`, `position:` and `skip:` as Pharo's matcher, in the same order, but fewer `position` queries (the links no longer save the whole state). A search while `hidden` is false gives the map also to a matcher built while `hidden` was true (or before the package was loaded, as Microdown's), and a matcher keeps its map after `hidden` becomes true: the answers are the same either way.
- **`VMPrimitiveOverrides hidden: true`** makes every override run Pharo's code (for `printStringBase:nDigits:`, with `at:put:`). The tests use it to compare both ways on generated inputs: sorts of numbers, of strings, and of mixtures the plugin refuses, base64 under 17 configurations of the encoder, including corrupted inputs, 4,272 Floats printed in 12 ways (bit patterns of every exponent, subnormals, powers of two and their neighbours, a tie, both signs), and 5,443 strings read by 16 readers (cases of the grammar, printStrings of Floats and Integers, decimals near the ties of two Floats), compared by value, class, the bits of Floats, and where the streams are left; regexes (`VMPrimitiveOverridesRegexTest`): 221 patterns of the image's methods, of its Regex tests and of Microdown's delimiters on 25 texts of the image, and 600 random patterns on 8 random strings each (with characters above 255), both case sensitive and not, each through 14 groups of the API of `RxMatcher` and of the regex methods of String, and two Microdown documents parsed into the same trees, the prefix blocks of 12 regexes on 1,110 characters and 4 other objects, with and without their map, which positions of a search replace Pharo's prefix block (none for building, matching, a search of 16 positions or one while `hidden`), and, by time, that a group repeated over 960 characters takes no longer than with Pharo's code; and chunks: the sources of one class in 8 of the image, and streams of text, terminators, separators, characters of 2 to 4 bytes, U+FEFF and bytes that are not UTF-8, read through buffers of every size; and the reading of sources: methods of the image in three orders, methods compiled between the reads (with the flush of the `.changes` file on and deferred, Epicea definitions included), a sources manager on new files to which whole, two-part and long chunks are appended between the reads, compared with a second manager on the same files that runs Pharo's code, and `getPreambleAt:` at every position of generated files.
  - `VMPrimitiveOverrides hasTimSort`, `hasSimdUTF`, `hasPrinting`, `hasFloatPrinting` and `hasNumberParsing` tell whether the VM has the plugins, a UtilsPlugin that prints integers (1.2), and one that prints Floats and reads numbers (1.3). The answer is asked once per session.
- **Speed** in milliseconds, with Pharo 15, Pharo's code → the override, median of 5 runs (of 7 for Floats, the reading of numbers and the reading of sources, these on one CPU, the images one after the other):

| | Cog (native) | WebAssembly (node) |
|---|---|---|
| `sort` of 100,000 SmallIntegers | 40 → 12 | 162 → 12 |
| `sorted` of 30,000 strings | 18 → 11 | 78 → 15 |
| `asSortedCollection` of 100,000 SmallIntegers | 28 → 11 | 92 → 14 |
| `base64Encoded` of 1 MB | 41 → 0.5 | 152 → 1 |
| `base64Decoded` of 1.3 MB (one line) | 78 → 1 | 367 → 3 |
| decoding of 1.3 MB in lines of 76 with CRLF | 83 → 3 | 378 → 7 |
| 100,000 `printString` | 23 → 13 | 100 → 26 |
| 100,000 `printStringBase: 16` | 28 → 11 | 127 → 23 |
| 100,000 `printStringBase: 10 nDigits: 8` (stock Pharo → the override) | 48 → 13 | 166 → 27 |
| 100,000 Float `printString` (`i / 7.0`) | 153 → 16 | 758 → 45 |
| 100,000 Float `printString` (random bit patterns) | 4230 → 19 | 7204 → 50 |
| 100,000 Float `printOn:` into one stream | 150 → 32 | 686 → 88 |
| 100,000 `asNumber` of Float printStrings | 189 → 21 | 826 → 48 |
| 100,000 `asNumber` of Integer printStrings | 60 → 18 | 259 → 43 |
| `NumberParser` over a text of 100,000 tokens | 101 → 32 | 448 → 99 |
| `sourceCode` of 33,788 methods (one class in 4, the classes and methods of this repository left out) | 658 → 157 | 2585 → 564 |
| `timeStamp` of 2,000 of them | 653 → 17 | 942 → 77 |
| `sourceCode` of the 10,157 methods of `Collections*` and `Kernel*` | 242 → 59 | 958 → 199 |
| the Epicea (Ring) definitions of 50 new methods | 8 → under 1 | 17 → 3 |
| `'[a-z]+@[a-z]+\.com' asRegex matchesIn:` 60 KB of text | 109 → 29 | 388 → 109 |
| `copyWithRegex: '[0-9]+' matchesReplacedWith: '#'` on 60 KB | 35 → 17 | 128 → 74 |
| `Microdown parse:` of 87 KB (the comments and some methods of two packages; Pharo 12's Microdown parses inline text without Rx) | 403 → 87 | 1463 → 392 |
| `Microdown parse:` of 80 short sections | 63 → 14 | 241 → 72 |
| `'((a)\|(b))+' asRegex matches:` 480 characters, best of 5 | 3.8 → 1.0 | 10 → 3 |
| `'(.)*' asRegex matches:` 300 lines of 100 to 150 characters, best of 9 | 67 → 34 | 225 → 121 |
| 3000 `'[a-z]+@[a-z]+\.com' asRegex` (building only), best of 9 | 81 → 81 | 320 → 319 |

- **The ZipPlugin** in the WebAssembly node VM (pharo-vm's lane 86, Pharo 15 with these methods): gzip of 283 KB 1136 → 35 ms, gunzip ×4 308 → 20 ms, a PNG of 256² written 506 → 28 ms and read 193 → 46 ms, an `.mcz` written 468 → 125 ms. The output is the same bytes as Pharo's code.
- **The MD5Plugin** (built only with `FEATURE_PLUGIN_MD5=ON` in pharo-vm) makes MD5 about 190 times faster, but only in an image with this package.
- **Unloading** the package removes the methods it replaced and leaves their classes without them. Start from a fresh image to get them back: the image's package cache holds no copy of Pharo's packages, so loading them again needs Pharo's repository (over the network). Do not unload the package in an image you keep. Do not unload `VM-Plugins-Primitives-Overrides`, `-Pharo12` or `-Pharo14` alone with Monticello: they hold `getPreambleAt:`, `readStreamAtFileIndex:atPosition:ifPresent:ifAbsent:` and the loop of `ChunkReadStream`, which every `sourceCode` and `timeStamp` needs, and Epicea reads sources while the unload removes them, so it stops halfway. `VMPrimitiveOverrides hidden: true` runs Pharo's code instead.
  - Unloading the whole package, by Monticello (`(MCWorkingCopy forPackageNamed: 'VM-Plugins-Primitives-Overrides') unload`) or by `removeFromSystem`, never ends in Pharo 15: once the printing of integers is removed, `SmallInteger>>#printOn:base:`, `Number>>#printStringBase:` and `Integer>>#printOn:base:length:padded:` call each other, and the image takes memory without bound (23 GB after 80 s). The same unload of an earlier version of the package, with fewer methods, stops at once at a `MessageNotUnderstood` (`Array>>#sort`) instead.
  - Unloading the regex methods alone (a package holding only the regex overrides and their helpers): the links of the regex matcher (`RxmPredicate`, `RxmSubstring`, `RxmBranch`, `RxmLookahaed`) then inherit `RxmLink>>#matchAgainst:`, which consumes nothing: `'abc' matchesRegex: 'abc'` answers false and `'aaa' matchesRegex: 'a*'` does not return, for new matchers and for those built before; `search:`, `matchesIn:` and Microdown's parser raise `MessageNotUnderstood` (`searchStream:`). Building a matcher still works. Compiling Pharo's six methods back (from a fresh image of the same version) gives Pharo's answers again, also for the matchers that a search had switched to the map and for Microdown's cached ones.
- **Upgrading** an image that loaded an earlier version with the package `VM-Plugins-Primitives-Overrides-Pharo13` (loaded in Pharo 13 and later, now replaced by `-Pharo12` for Pharo 12 and 13 and `-Pharo14` for Pharo 14 and later): Metacello keeps the baseline it loaded, which names `-Pharo13`, and stops with `NotFound`. Add `get` before `load:` so that it reads the new baseline. After the load, the baseline gives Pharo 13 its own `ChunkReadStream>>#next` back (the old package held the one of Pharo 14, which reads `]lang[` tags otherwise) and removes the emptied `-Pharo13` (`VMPrimitiveOverrides class>>#forgetPharo13Package`).

## Notes on the UtilsPlugin

- **`Float>>#times:plus:`** converts its arguments with `asFloat`. Its Smalltalk twin computes the exact value with Fractions and rounds it once, to the nearest Float, ties to even. It does not use `asFloat` for that: on Pharo 12, `LargeNegativeInteger>>#asFloat` does not always answer the nearest Float.
- **`strtok:inclusive:` treats every delimiter character on its own**, so CR LF makes an empty field when `inclusive` is true. `linesIncludeEmptySubstrings:` follows `#lines`, where CR LF ends one line.
- **The Bézier scheme** is that of the original plugin: a recurrence of fused products and sums. t = 0 answers the first control point and t = 1 the last one. Outside [0, 1] it extrapolates, with IEEE infinities and NaNs where it divides by zero.
- **`KnuthRandom`** keeps its state in the `state` of `Random`, plain objects that survive an image save. Only the low 30 bits of the seed count, as in Knuth's code. Its Smalltalk twin translates Knuth's `ranf_start` and `ranf_array`, and checks his own test value.
- **`SplitMix64`** keeps its 64-bit state in the `state` of `Random`, a DoubleWordArray of 1, as `Random` does: any integer seeds it, modulo 2^64. `nextInteger64` answers an output in [0, 2^64), `next` a Float from its top 53 bits, and `fill:` or `nextIntegers64:` many outputs at once (one primitive). It needs version 1.1 of the plugin; with an older one it answers through its Smalltalk twin.

## History

This repository first held the Smalltalk side of the plugins of the `pharo-10` branch of pharo-vm: Cairo and Pango, DateTimeFormatter, an older timsort, and these primitives. It now holds the features of the UtilsPlugin of `pharo-12` (four ported ones, and SplitMix64), and the Smalltalk side of the CairoPlugin of `pharo-12`, a new design (patches of Athens-Cairo installed at run time, on the cairo the FFI loads); the old code is in its history. The timsort lives in [timsort.st](https://github.com/massimo-nocentini/timsort.st).

## Licence

MIT (`LICENSE`). The plugin runs Knuth's `rng-double.c` unchanged; it is in the public domain "as long as you make absolutely no changes", and `UtilsPluginSmalltalk` is a translation of it. It runs Sebastiano Vigna's `splitmix64.c` unchanged too, which he dedicated to the public domain; `UtilsPluginSmalltalk` translates it as well.
