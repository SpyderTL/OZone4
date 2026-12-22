# Portable Console Operating System — Startup Spec (Version 0.66)

## 1. Goal

Build an operating system with:

- One portable core: kernel, object system, and a console shell (read, evaluate, print loop).
- A small platform layer per machine: screen, keyboard, disk, clock.
- A common set of classes. Objects are made from classes. Functions are called on
  objects and can be chained, like a JavaScript console:

  ```
  > "hello".Upper().Reverse()
  OLLEH
  > ObjectList.Create().Add(3).Add(1).Add(2).Sort().Map(String.Create)
  [1, 2, 3]
  ```

  Version 0 uses parentheses for calls with arguments (`obj.Name(arg)`). A
  zero-argument method can drop the parentheses: `obj.Name` means `obj.Name()`.
  Both forms work and give the same result.

- An abstract console with two operations only: write one ASCII character, and
  receive an event for one input character. Line editing, echo, and
  auto-complete are core logic, so every platform behaves the same.

- A shell with no commands and no variables. Every line is one expression: a
  chain of method calls. A chain starts at a class (a static method call) or at
  a literal. There are no predefined objects. Static methods on classes take
  that role. The shell cannot create objects; objects come only from static
  methods that return them.

- Naming: class names and function names use proper case (PascalCase): each
  word starts with a capital letter, with no underscores. Keywords and literals
  (`true`, `false`, `null`, `new`, `this`) stay lowercase.

Not in version 0: one binary for all platforms (WebAssembly or a bytecode
virtual machine is a later task), networking, multitasking, multiple users.

## 2. Architecture

```
+---------------------------------------------+
|  Core (same design on every platform)       |
|  - parser / evaluator for shell lines       |
|  - object system + class table              |
|  - heap and memory manager                  |
|  - built-in classes (String, Integer, ...)  |
|  - shell: line editor, echo, auto-complete  |
+---------------------------------------------+
|  Platform layer (small, one file per port)  |
|  - ConsoleWrite(c)       one ASCII character|
|  - input event           one character, incl.|
|                          carriage return,   |
|                          delete, tab        |
|  - FileOpen/Read/Write/Close                |
|  - ClockTicks()                             |
+---------------------------------------------+
|  Hardware / host operating system           |
+---------------------------------------------+
```

Rule: the core calls only the platform functions. No hardware access anywhere
else.

Firmware rule: on bare-metal targets, firmware may run during boot to load the
operating system. Once the operating system starts, it must use the hardware
directly. No firmware routine is called after that point, and the port
replaces any firmware interrupt handlers with its own.

Implementation language: assembly only, on every platform, including Windows
and Linux. There is no shared source file. Each platform gets its own assembly
version of the core and of the platform layer, written to follow this spec.
The spec, the class and method names, and the startup test script are what
keep the platforms the same.

A port is not a translation of another port. It is a fresh assembly
implementation of the same design. Use the simplest instruction sequences that
meet the size and speed budgets, and keep the memory layout of objects the same
in spirit: class pointer first, then data.

Planned assemblers and toolchains per platform:

| Platform / target      | Assembler / toolchain                  |
|------------------------|----------------------------------------|
| Commodore 64           | ca65 / KickAssembler (6502)            |
| Linux x86-64           | NASM or GAS                            |
| Windows x64            | NASM (COFF output) or MASM             |
| Bare metal 8086, 286   | NASM (16-bit real mode, raw image)     |
| Bare metal 386         | NASM or GAS (32-bit protected mode)    |
| Bare metal x86-64      | NASM (64-bit long mode, raw image)     |
| Raspberry Pi (all models) | GNU ARM assembler (arm-none-eabi-as) or LLVM |
| Later ports            | the standard assembler of the processor |

Platform layer rules stay the same. For example, the Linux port uses system
calls for character input and output, and the Windows port uses the console
functions. Both must present the same abstract console (section 3).

## 3. Console interface (abstract)

Output:

```
ConsoleWrite(c)      write one ASCII character, code 0x20..0x7E
ConsoleClear()       optional; port may make it a no-op
```

The port shows the character at the cursor and moves the cursor. Automatic line
wrap is allowed. The port must not echo input and must not edit lines.

Input: the port delivers one event for each character the user types.
The core registers one callback:

```
OnInput(c)
```

Characters the core uses:

| Input | Character | Code |
|-------|-----------|------|
| Carriage return / Enter | Carriage return | 0x0D |
| Delete one character (Backspace or Delete key) | Delete | 0x7F |
| Tab (used for auto-complete) | Tab | 0x09 |
| Printable characters | ASCII | 0x20..0x7E |

Rules for the port:

- Translate keys to these characters. Example for the Commodore 64: RETURN
  gives carriage return, the DELETE key gives delete, the cursor and function
  keys are ignored in version 0.
- Send one event per key. No key repeat logic in the port; the core decides.
- No input buffering beyond one pending character, if the platform needs it.
- Echo, cursor movement for editing, and history are done by the core: on each
  `OnInput` the shell calls `ConsoleWrite` as needed (for example, it writes
  the typed character back, and on delete it writes carriage return, spaces, or
  the needed backspace sequence).

Because both sides use ASCII only, every platform shows the same text: the port
maps ASCII to its own screen codes (Commodore 64 screen codes and PETSCII;
Unicode on modern terminals).

## 4. Object model

- Every value is an object. Every object has two fields: a reference to its
  Class object, and a `MemorySpan` that holds its data. A MemorySpan gives the
  start address and the length of the bytes of the data in memory. The Class
  object describes the class of the   object: its name, its parent class, and its
  method table. A Class is also an object. A Class has `GetName()` (the class
  name, a String), `GetParent()` (the parent Class object, or `null` when the
  class has no parent), `GetSize()` (the size in bytes of the data of an object
  of the class, an Integer32), `GetMethods()` (an ObjectList of `Method` objects, one
  for each instance method of the class), and `GetStaticMethods()` (an
  ObjectList of `Method` objects, one for each static method of the class).
  A Method object describes one method: its
  `GetName()` (a String), its `GetReturnValue()` (the Class object of the
  value the method returns), and its `GetArguments()` (an ObjectList of Class
  objects, the class of each argument in order; an empty list when the method
  takes no argument). Objects of the same class have the
  same method table; their MemorySpans can have different lengths, for example
  an array of 4 bytes and an array of 16 bytes.
- Every object has two methods from its base: `GetClass()` returns the Class
  object of the object, and `GetMemorySpan()` returns its MemorySpan. These two
  methods are on every object, the fixed objects (`true`, `false`, `null`) and
  Class objects included. They are not listed again in the class tables. With
  them the shell can read the Class of an object and the data bytes of the
  object. A MemorySpan has `GetStart()` and `GetLength()` (each an Integer32):
  the first address of the data, and the number of bytes in the data. A Class
  has `GetSize()`, the size in bytes of the data of one object of that class.
- A class has a name, a parent class, and a table of methods (name + function).
  A method is either an instance method or a static method.
- An instance call `obj.Name(args)` looks up `Name` in the class of `obj`, then
  in its parent, and so on.
- A static call `Class.Name(args)` looks up `Name` in the static method table
  of `Class`, then in its parent class.
- A method receives `this` (the object, or the class for a static method) plus
  the arguments and returns one value. That return value becomes the receiver
  for the next `.Name` in a chain.
- A method with no result of its own returns `this` instead, so a chain can
  continue. For example, `List.Add` returns the list, `File.Close` returns the
  file, and `Console.PrintLine` returns the Console class. `System.Reset`
  returns `this` when the platform cannot reset; when it can, it never returns.
- A property is a simple pair of methods: `GetX()` returns the value, and
  `SetX(value)` sets it and returns `this`. A property that never changes has
  only `GetX()`. A property is called like any other method; for example, an
  Image has `GetWidth()` and `GetHeight()`, and `image.GetWidth` is the same call
  without parentheses.
  `System.Shutdown` never returns when the platform can shut down; when it
  cannot, it returns an Error object (see section 6).
- A method can return an Error object when it cannot do its job, for example on
  overflow, on division by zero, or on a missing file. The Error class is in
  section 6. The shell stops the chain at that call and shows the error text
  (section 5).
- Values are strings (byte arrays), lists, integer objects, and instances of
  built-in classes. Every integer has an explicit size, and the same size works
  the same way on every platform: Integer8 (8 bits), Integer16 (16 bits),
  Integer32 (32 bits), Integer64 (64 bits). There is no unsized integer type.
  Booleans use two fixed objects, `true` and `false`, both of class `Boolean`. The
  literal `null` is a fixed object of class `Null`. `Boolean.ToString` returns the
  text "true" for `true` and "false" for `false`, so booleans print as text.
- Integer arithmetic: operands must be of the same class. The result has that
  class. To mix sizes, convert first with `ToInteger16` and so on. The result
  is the same on every platform, whether the platform does the math in hardware
  or in a software routine.
- Overflow: by default, `Add`, `Subtract`, `Multiply`, and `Divide` return
  an Error object when the result cannot fit the class, with the message
  `Integer8 overflow in Add` (the console shows it as
  `error: Integer8 overflow in Add`). A separate set of methods does the same
  math but wraps the result instead: `AddWrap`, `SubtractWrap`, `MultiplyWrap`,
  `DivideWrap`. Wrapping gives the low bits of the true result, and the result
  is the same on every platform.
- `Divide` and `Remainder` by zero return an Error object. The only overflow
  case for `Divide` is the smallest value of a class divided by -1;
  `DivideWrap` wraps that one. `Remainder` cannot overflow and has no wrap
  method.
- Integer literals: no suffix means Integer16 (`3`). A suffix after a colon
  sets the class: `3:8`, `3000:16`, `70000:32`, `5000000000:64`. A literal
  that does not fit its class gives an Error object.
- There is no `new` and no constructor call in the shell. An object is made only
  by a static method that returns it.
- There are no predefined objects. Where other systems would have a ready-made
  object, this system has a static method on its class instead: `Console.Print`
  in place of a `console` object, `Clock.Ticks` in place of a `clock` object.
- Memory: heap of fixed-size cells plus a byte area for strings/lists. A fixed-size
  cell holds the Class reference and the MemorySpan (start and length) of one
  object; the data bytes live in the byte area. A MemorySpan can point anywhere
  in memory, for example to the memory of a device. The Session object keeps the
  list of objects in use and the list of unused objects (section 6). An unused
  object is recycled for a new object of the same class and the same data size;
  its memory is freed by `Session.Clean` or when memory is needed. The heap size
  is a per-platform constant.

## 5. Shell behavior and language (version 0)

The shell keeps a current input line. On each `OnInput(c)`:

- A printable character: add it to the line and write it with `ConsoleWrite`.
- Delete: remove the last character and write the characters needed to update
  the screen using `ConsoleWrite` only.
- Tab: auto-complete. At the start of the line, complete from the class names.
  After a `.`, complete from the method names of the receiver: the static
  methods if the receiver is a class name, otherwise the instance methods of
  the known class, or all method names if the type is not known yet. If there
  is one match, insert it. If there are several, write the common prefix and
  list the matches on the next lines.
- Carriage return: write carriage return, evaluate the line, then:
  - If the result is an Error object, call `ToString()` on it and write the
    error text on the next line.
  - Otherwise, call `ToString()` on the final resulting object and write the
    text on the next line.
  - Then write the prompt `>` and wait for the next line of code.

There are no commands, no variables, and no assignment. Each line is one
expression:

```
<chain>
```

A chain is:

```
<chain> ::= <start> ( . <Name> [ ( [ <arg>, ... ] ) ] )*
<start> ::= <Class> [ ( [ <arg>, ... ] ) ]      static method call
          | <literal>                            integer, "string", true, false, null
<arg>   ::= <literal> | <chain>
```

A method is called on the object before it. Each argument is an expression: a
literal or a chain. That chain can be a method call on another object, so the
result of one method can be passed as an argument to another method, as in
`ObjectList.Create().Add(Integer16.Create(3).Add(4))`.

Examples (each line starts at the `>` prompt):

```
> "hello".Upper().Reverse()
OLLEH
> ObjectList.Create().Add(3).Add(1).Add(2).Sort.GetSize
3
> Integer8.Create(100).AddWrap(Integer8.Create(100))
-56
> "hi".GetClass().GetName
String
> File.Open("missing.txt").Read()
error: File.Open failed: missing.txt
>
```

Evaluation is left to right. Error display: when a method returns an Error
object, the chain stops at that call. The console calls `ToString()` on the
Error and writes the one line it returns, for example
`error: String has no function "Foo"`. The shell then continues with the next
line. Every other error that the evaluator finds, such as a syntax error, an
unknown class name, or a line that starts with a class name and has no method
call, also produces an Error object and is shown the same way.

## 6. Built-in classes for version 0

The built-in classes are the same on all platforms. Every port has the same
classes, the same static methods, and the same instance methods, with the same
names and the same behavior. A port must not add, remove, or rename a method.
The only difference between platforms is the data that describes the local
machine, for example the list that `System.GetDevices()` returns. If a port has
no device of some kind, the list is shorter; the method still exists.

Static methods are marked with `*`.

| Class  | Static methods | Instance methods |
|--------|----------------|------------------|
| Integer8, Integer16, Integer32, Integer64 | `Create(x)` | `Add`, `Subtract`, `Multiply`, `Divide`, `AddWrap`, `SubtractWrap`, `MultiplyWrap`, `DivideWrap`, `Remainder`, `Compare`, `ToString`, `ToInteger8`, `ToInteger16`, `ToInteger32`, `ToInteger64` |
| String | `Create(x)` | `Upper`, `Lower`, `Reverse`, `Length`, `Get`, `Concat`, `Compare` |
| List (base, child of Array) | (none) | `GetSize()`, `Get(index)`, `Set(index, value)`, `Add(value)`, `Remove(index)`, `GetCapacity()`, `First`, `Last`, `Rest`, `Sort`, `Map` (later) |
| ObjectList, ByteList, Integer8List, Integer16List, Integer32List, Integer64List, StringList (children of List) | `Create()`, `Create(capacity)` | (same as List) |
| File   | `Open(path)` | `Read`, `Write(text)`, `Close`, `Lines`, `GetReader()`, `GetWriter()` |
| Console| `Print(s)`, `PrintLine(s)`, `ReadLine()`, `GetRenderer()` | (none) |
| Clock  | `Ticks()` | (none) |
| System | `Version()`, `GetPlatform()`, `GetDevices()`, `GetConsoleDevices()`, `GetKeyboardDevices()`, `GetClockDevices()`, `GetStorageDevices()`, `GetGraphicsDevices()`, `GetAudioDevices()`, `GetNetworkDevices()`, `GetMemory()`, `GetSessions()`, `Shutdown()`, `Reset()` | (none) |
| Error  | (none) | `GetMessage()`, `ToString` |
| Session | `GetCurrent()`, `Clean()`, `Reset()` | `GetConsole()`, `GetUser()`, `GetUsedObjects()`, `GetUnusedObjects()` |
| User   | (none) | `GetName()`, `ToString` |
| Boolean | `True()`, `False()` | `ToString` |
| Null   | `Value()` | (none) |
| Class  | (none) | `GetName()`, `GetParent()`, `GetMethods()`, `GetStaticMethods()`, `GetSize()` |
| Method | (none) | `GetName()`, `GetReturnValue()`, `GetArguments()` |
| Device | (none) | `GetName()`, `GetKind()` |
| StorageDevice (child of Device) | (none) | `GetRemovable()`, `GetBlockSize()`, `ReadBlock(index)`, `WriteBlock(index, block)`, `GetReader()`, `GetPartitions()`, `GetFileSystem()` |
| RemovableStorage (child of StorageDevice) | (none) | `Eject` |
| Partition | (none) | `GetBlockSize()`, `ReadBlock(index)`, `WriteBlock(index, block)`, `GetReader()`, `GetFileSystem()` |
| FileSystem (base) | (none) | `GetReader()`, `GetFiles()`, `GetAllFiles()`, `GetFolders()`, `GetAllFolders()` |
| CommodoreFileSystem, FatFileSystem, ExtFileSystem (children of FileSystem) | (none) | (same as FileSystem) |
| Folder | (none) | `GetName()`, `GetFiles()`, `GetAllFiles()`, `GetFolders()`, `GetAllFolders()` |
| Array (base) | (none) | `GetSize()`, `Get(index)`, `Set(index, value)`, `First()`, `Last()`, `Span(index, length)` |
| Span (child of Array) | (none) | (same as Array) |
| ByteArray, Integer8Array, Integer16Array, Integer32Array, Integer64Array, StringArray, ObjectArray (children of Array) | `Create(size)` | (same as Array) |
| MemoryByteArray (child of Array) | (none) | (same as Array), `GetReader()`, `GetWriter()` |
| MemorySpan | (none) | `GetStart()`, `GetLength()`, `ToString` |
| Reader (base) | (none) | `GetPosition()`, `SetPosition(index)`, `Skip(length)`, `ReadByte()`, `ReadArray(count)` |
| ArrayReader (child of Reader) | `Create(array)` | (same as Reader) |
| ListReader (child of Reader) | `Create(list)` | (same as Reader) |
| StorageReader (child of Reader) | `Create(device)` | (same as Reader) |
| MemoryReader (child of Reader) | `Create()` | (same as Reader) |
| FileReader (child of Reader) | (none) | (same as Reader) |
| FileSystemReader (child of Reader) | (none) | (same as Reader) |
| Writer (base) | (none) | `GetPosition()`, `SetPosition(index)`, `Skip(length)`, `WriteByte(value)`, `WriteArray(bytes)` |
| ArrayWriter (child of Writer) | `Create(array)` | (same as Writer) |
| ListWriter (child of Writer) | `Create(list)` | (same as Writer) |
| StorageWriter (child of Writer) | `Create(device)` | (same as Writer) |
| MemoryWriter (child of Writer) | `Create()` | (same as Writer) |
| FileWriter (child of Writer) | (none) | (same as Writer) |
| GraphicsDevice (child of Device) | (none) | `SetGraphicsMode()`, `GetModes()`, `SetMode(width, height, colors)`, `Clear(color)`, `SetPixel(x, y, color)`, `GetRenderer()` |
| Vic2GraphicsDevice, VgaGraphicsDevice (children of GraphicsDevice) | (none) | (same as GraphicsDevice) |
| DisplayMode | (none) | `GetIndex()`, `GetWidth()`, `GetHeight()`, `GetColorCount()` |
| Renderer (base) | (none) | `SetPixel(x, y, color)`, `DrawLine(x1, y1, x2, y2, color)`, `DrawHorizontalLine(x, y, length, color)`, `DrawVerticalLine(x, y, length, color)`, `DrawRectangle(x, y, width, height, color)`, `FillRectangle(x, y, width, height, color)`, `DrawImage(image, x, y)` |
| Vic2Renderer, VgaRenderer, ConsoleRenderer, ImageRenderer (children of Renderer) | (none) | (same as Renderer) |
| Image | `Create(width, height)` | `GetWidth()`, `GetHeight()`, `GetRenderer()` |
| AudioDevice (child of Device) | (none) | `Play(clip)`, `Stop()` |
| SidAudioDevice, SoundBlasterAudioDevice (children of AudioDevice) | (none) | (same as AudioDevice) |
| AudioClip (base) | (none) | `GetChannelCount()`, `GetSampleCount()`, `GetSampleRate()`, `GetSample(channel, index)`, `SetSample(channel, index, value)` |
| AudioClip8, AudioClip16, AudioClip32 (children of AudioClip) | `Create(channelCount, sampleCount, sampleRate)` | (same as AudioClip) |
| NetworkDevice (child of Device) | (none) | `GetHardwareAddress()`, `GetNetworks()`, `Connect(network, password)`, `EnablePromiscuousMode()`, `DisablePromiscuousMode()` |
| Network | (none) | `GetName()`, `GetSignalStrength()`, `GetVirtualNetworkId()` |
| NetworkConnection | (none) | `Send(packet)`, `Receive()`, `Close()`, `GetInternetConnection()` |
| InternetConnection | (none) | `GetNetworkConnection()`, `GetIPAddress4()`, `GetIPAddress6()`, `GetGatewayAddress4()`, `GetGatewayAddress6()`, `GetDnsAddress()`, `Send(packet)`, `Receive()`, `GetAddress(name)` |
| InternetPacket | `Create(sourceAddress, destinationAddress, data)` | `GetSourceAddress()`, `GetDestinationAddress()`, `GetData()` |
| TcpPacket (child of InternetPacket) | `Create(sourceAddress, sourcePort, destinationAddress, destinationPort, data)` | `GetSourcePort()`, `GetDestinationPort()` |
| UdpPacket (child of InternetPacket) | `Create(sourceAddress, sourcePort, destinationAddress, destinationPort, data)` | `GetSourcePort()`, `GetDestinationPort()` |
| IPAddress | `Create(bytes)` | `ToString()`, `GetBytes()` |

Every built-in class has the instance method `ToString()`. The console calls it
to print the result of a line. The table below gives the text that `ToString()`
returns for each class:

| Class | Text from `ToString()` |
|-------|------------------------|
| Integer8, Integer16, Integer32, Integer64 | The number in decimal, with a minus sign when negative, for example `-56` |
| String | The text of the string, unchanged |
| Boolean | `true` or `false` |
| Null | `null` |
| Session | `session` |
| User | The user name from `GetName()` |
| Console object from `Session.GetConsole()` | `console` |
| Error | `error: ` and the message, for example `error: File.Open failed: missing.txt` |
| Class | The class name, for example `String` |
| Method | The method name, for example `Add` |
| Array, Span, MemoryByteArray, List, and their children | The values between `[` and `]`, with `, ` between them; an empty array or list is `[]`. A Byte array or Byte list prints numbers, for example `[1, 2, 3]`. A String array or String list prints the strings in double quotes, for example `["a", "b"]`. Any other array or list prints each value with that value's `ToString()`, for example `[1, 2, 3]` |
| Reader and its children | `reader at ` and the position, for example `reader at 4` |
| Writer and its children | `writer at ` and the position, for example `writer at 0` |
| File | `file ` and the path, for example `file notes.txt` |
| Folder | `folder ` and the folder name, for example `folder notes` |
| FileSystem and its children | The class name, for example `FatFileSystem` |
| Device and its children | The class name, `: `, and the name from `GetName()`, for example `SidAudioDevice: MOS 6581` |
| DisplayMode | The width, `x`, the height, `, `, the color count, and ` colors`, for example `320x200, 16 colors` |
| Renderer and its children | The class name, for example `Vic2Renderer` |
| Image | The width, `x`, the height, and ` image`, for example `320x200 image` |
| AudioClip and its children | The class name, `: `, the channel count, ` channels, `, the sample rate, ` samples per second, `, the sample count, and ` samples`, for example `AudioClip16: 2 channels, 44100 samples per second, 1000 samples` |
| Network | The network name from `GetName()` |
| NetworkConnection | `network connection` |
| InternetConnection | `internet connection ` and the text of the type 4 address, for example `internet connection 192.168.1.10` |
| InternetPacket and its children | The class name, a space, the source address and port, ` -> `, and the destination address and port. A TcpPacket or UdpPacket shows the port after the address with a colon between, for example `TcpPacket 192.168.1.10:80 -> 93.184.216.34:50000`. An InternetPacket has no port and shows only the addresses, for example `InternetPacket 192.168.1.10 -> 93.184.216.34` |
| IPAddress | The text described above, for example `192.168.1.10` |
| MemorySpan | `MemorySpan at `, the start address in decimal, `, length `, and the length in decimal, for example `MemorySpan at 4096, length 16` |

Every user session has a `Session` object. `Session.GetCurrent()` returns the
Session object of the current shell. `System.GetSessions()` returns an
ObjectList of the Session objects of all user sessions that are active now.
A Session has references to the Console
object of the session (`GetConsole()`), the User object of the session
(`GetUser()`), an ObjectList of all objects currently in use
(`GetUsedObjects()`), and an ObjectList of objects no longer in use
(`GetUnusedObjects()`). An object in this second list can be recycled when a
new object of the same class and the same data size is needed, or its memory
can be freed when memory is needed. `Session.Clean()` frees the memory of all
unused objects and returns `this`; the unused list is then empty.
`Session.Reset()` frees all used and unused objects and returns `this`; after
it, the session holds only its Console, its User, and the objects they need.
`Session.Clean` and `Session.Reset` act on the session of the current shell.
A User object has a name, returned by `GetName()` as a String.

`Console.ReadLine()` returns a String. `File.Open` returns a File object.
`ObjectList.Create()` returns an empty ObjectList. `String.Create(x)` makes a String
from any value.
`Integer16.Create(x)` and the other integer classes make an integer of that class
from a string or from another integer.

The `System` class is the entry point to the resources of the local machine.
`System.GetDevices()` returns an ObjectList of all Device objects. The
`System.GetConsoleDevices()`, `GetKeyboardDevices()`, `GetClockDevices()`,
`GetStorageDevices()`, `GetGraphicsDevices()`, `GetAudioDevices()`, and
`GetNetworkDevices()` methods return the devices of one kind. Each Device has a
`GetName()` (a String) and a `GetKind()` (a String, for example "console", "keyboard",
"clock", "storage", "graphics", "audio", or "network"). On the Commodore 64
the list can hold the console, the keyboard, disk drive 8, the clock, the VIC-II
graphics device, and the SID audio device. `System.GetStorageDevices()` returns
the part of that list with the devices of one kind: here the disk drive. The
other `Get...Devices()` methods on `System` work in the same way: each one
returns an ObjectList of all devices of that kind, including child classes. If
there is no device of that kind, the list is empty.
On Linux it can hold the terminal, the keyboard, the fixed disks, the removable
disks, the clock, and so on. Programs use the same calls on every platform; only
the list contents differ.

Storage devices are included, both fixed and removable. A storage device is a
`StorageDevice` object (a child of `Device`) with a `GetRemovable()` method that
returns `true` or `false`. A removable storage device is a `RemovableStorage`
object (a child of `StorageDevice`). It adds `Eject()`, which prepares the
device for removal and returns the device so a chain can continue. A fixed
storage device has no `Eject` method; a call to it is an error. Examples: on
the Commodore 64, disk drive 8 is removable (the disk can be taken out); on a
Raspberry Pi, the SD card is removable; on Linux, a fixed disk is not removable
and a USB stick is.

`System.GetDevices()` also returns one or more `GraphicsDevice` objects, one for
each display that can show graphics. Its `GetKind()` is "graphics". Examples of child
classes are `Vic2GraphicsDevice` for the VIC-II chip in the Commodore 64 and
`VgaGraphicsDevice` for a VGA display.

A GraphicsDevice can switch its display to graphics mode, clear the screen, and
set pixels. `SetGraphicsMode()` switches the display connected to that device to
graphics mode and returns the device. The console keeps working; on a display
where text and graphics cannot show together (for example the Commodore 64),
the written console text is not visible while graphics mode is on. `Clear(color)`
fills the whole screen with the color and returns the device. `SetPixel(x, y,
color)` sets the pixel at column x and row y (0, 0 is the top left pixel) and
returns the device. A coordinate outside the screen returns an Error object. A
color from 0 to the device's color count minus 1 is drawn as it is (for the
Commodore 64 VIC-II, 0 to 15). Any other color draws the closest color that the
device can show.

A GraphicsDevice has a list of display modes. Each mode is a resolution and a
color count. `GetModes()` returns the list of modes the device supports, as an
`ObjectList` of `DisplayMode` objects. Each DisplayMode has `GetIndex()` (the
position in the list, starting at 0), `GetWidth()`, `GetHeight()`, and
`GetColorCount()`.
`SetMode(width, height, colors)` sets the display connected to the device to
that mode and returns the device. The `colors` value is a color count from
`GetModes()`. If the device does not support that mode, `SetMode` returns an
Error object and the mode does not change:

```
> System.GetDevices().Get(2).SetMode(320, 200, 16)
> System.GetDevices().Get(2).SetMode(1234, 567, 16)
error: Graphics mode 1234x567 with 16 colors is not available
```

The screen size and the color count of the device are those of the current
mode. The console keeps working in every mode.

`GetRenderer()` returns the renderer for the device: a child of `Renderer`, for
example `Vic2Renderer` or `VgaRenderer`. A renderer draws lines and shapes. It
uses the graphics hardware when the device supports the operation in hardware,
and draws in software when it does not; the result is the same. `DrawLine(x1,
y1, x2, y2, color)` draws a line between two points. `DrawHorizontalLine(x, y,
length, color)` and `DrawVerticalLine(x, y, length, color)` draw one horizontal
or vertical line; they are included for speed. `DrawRectangle(x, y, width,
height, color)` draws the outline of a rectangle, and `FillRectangle(x, y,
width, height, color)` fills it. All renderer methods return the renderer
(`this`), so a chain can continue. A shape that goes outside the screen returns
an Error object. When a drawing method uses a color that the target cannot show,
it draws the closest color that the target can show instead. Closest means the
available color with the smallest difference in red, green, and blue values.
`DrawImage(image, x, y)` draws the whole image on the target of the renderer,
with the top left pixel of the image at (x, y), and returns the renderer
(`this`). `DrawImage` never returns an Error object. If the image is partly or
fully outside the available area, the pixels outside the area are simply not
drawn.

Storage devices read data in blocks. A block is a `ByteArray` of bytes, with
the size returned by `GetBlockSize()`. `StorageDevice.GetBlockSize()` returns
the block size in bytes.
`StorageDevice.ReadBlock(index)` returns the block at that index, counting from
0. `StorageDevice.WriteBlock(index, block)` writes a ByteArray of exactly that many
bytes as the block at that index. A wrong size or an index outside
the range returns an Error object.
`StorageDevice.GetReader()` returns a `StorageReader` for the whole device, the
same as `StorageReader.Create(device)`. Storage devices have no `GetWriter`
method.

`StorageDevice.GetPartitions()` returns an ObjectList of `Partition` objects. If the
device has no partition table (for example, a Commodore 64 floppy disk), the
list holds one Partition that covers the whole device. A Partition has the same
`GetBlockSize()`, `ReadBlock(index)`, and `WriteBlock(index, block)` methods; its
blocks are the blocks of the device inside that partition. `Partition.GetReader()`
returns a `StorageReader` for the bytes of the partition, from its first block.

`StorageDevice.GetFileSystem()` returns the file system on the whole device, and
`Partition.GetFileSystem()` returns the file system in that partition. The
result is an object of a specific child class of `FileSystem`, for example
`CommodoreFileSystem` for a Commodore 64 disk, `FatFileSystem` for FAT on a
Raspberry Pi SD card, or `ExtFileSystem` for ext4 on Linux. If the content has
no known file system, the method returns an Error object. All file system read
and write logic lives in these specific classes.

`FileSystem.GetReader()` returns a `FileSystemReader`. It reads the bytes of the
file system in order: from block 0 of the device, or from the first block of
the partition that holds the file system. File systems have no `GetWriter`
method.

All `FileSystem` objects have `GetFiles()`, `GetAllFiles()`, `GetFolders()`, and
`GetAllFolders()`. For a file system object, the starting point is its root
folder. `GetFiles()` returns an ObjectList of File objects in that folder only.
`GetAllFiles()` returns an ObjectList of File objects in that folder and in all
folders below it. `GetFolders()` returns an ObjectList of Folder objects directly
in that folder. `GetAllFolders()` returns an ObjectList of all Folder objects
in that folder and
below it. `Folder` objects have a `GetName()` and the same four methods, with that
folder as the starting point.

`Array` is the base class for all array types. An array holds values of one
type, indexed from 0 to `GetSize()` - 1. `GetSize()` returns the count. `Get(index)` returns
the value at that index. `First()` returns the element at index 0, and `Last()`
returns the element at the last index (`GetSize()` - 1); an empty array returns
an Error object. `Set(index, value)` writes the value at that index and
returns the array (`this`), so a chain can continue. The value must fit the
element type; a value that does not fit, or an index outside the range, returns
an Error object.
Each specific array class holds one type of value: `ByteArray` holds bytes
(values 0 to 255), the others hold values of the class in their name, and
`ObjectArray` holds values of any type. Each specific array class has
`Create(size)`, which returns an array of that size, filled with zero (or with
`null` for `StringArray` and `ObjectArray`).

`Array.Span(index, length)` returns a `Span` object. A Span is a child of Array
and acts like an Array made of a subset of the parent array elements: elements
`index` to `index + length - 1` of the parent. Its own indexes start at 0, so
`Span(3, 4).Get(0)` is the parent's element 3, and `GetSize()` returns `length`. It
uses the same element type as the parent array (for example, a Span of a
`ByteArray` holds bytes). A Span points at the parent elements and does not copy
them: `Get` reads the parent element, and `Set` writes the parent element. An
index or length outside the parent range returns an Error object.

`List` is the base class for list types and a child of `Array`, so a list has
`GetSize()`, `Get`, `Set`, and `Span`. A list is dynamic: it grows by itself and has
no fixed size. Each specific list class holds one type of value, like the array
classes: `ObjectList` holds values of any type, `ByteList` holds bytes,
`StringList` holds strings, and so on. Each specific list class has `Create()`
and `Create(capacity)`. `GetCapacity()` returns the number of elements the list has
room for. `Create()` uses a capacity of 8; `Create(capacity)` uses the given
capacity, which must be 0 or more (otherwise an Error object). `Add(value)` puts
the value at the end and returns the list. When the list is full, `Add` doubles
its capacity (8 becomes 16, 16 becomes 32, and so on). `Remove(index)` deletes
the element at that index; later elements move down by one place, and the method
returns the list. An index outside the range returns an Error object. `First()`
and `Last()` return the first or last element; an empty list returns an Error
object. `Get`,
`Set`, and `Span` work as on any Array, over the current elements.

`Reader` is the base class for sequential readers. A reader keeps a position:
the index of the next byte to read. `GetPosition()` returns that index, which starts
at 0. `SetPosition(index)` puts the position at `index` and returns the reader
(`this`). `Skip(length)` moves the position forward by `length` bytes without
reading them and returns the reader (`this`). A position from 0 to the end of
the source is valid; a negative position, a position past the end, or a skip
past the end returns an Error object, and the position does not change.
`ReadByte()` returns the next byte as an Integer16 value from 0 to 255 and
moves the position forward by 1. `ReadArray(count)` returns a ByteArray of the
next `count` bytes and moves the position forward by `count`. A read that goes
past the end returns an Error object, and the position does not change. Each
source has its own reader class, made by a static `Create` method:

- `ArrayReader.Create(array)` reads the bytes of an Array in index order. A byte
  array (ByteArray, MemoryByteArray, or a Span of one) gives one byte per
  element. An integer array gives the bytes of each element in little-endian
  order. A StringArray or ObjectArray holds no byte data, so `Create` returns an
  Error object.
- `ListReader.Create(list)` reads a List the same way as an Array.
- `StorageReader.Create(device)` reads a StorageDevice from block 0, byte 0,
  and goes on across blocks in order. It reads blocks with `ReadBlock`.
- `MemoryReader.Create()` reads system memory from address 0 upward. It is a
  live view, like `System.GetMemory()`. `MemoryByteArray.GetReader()` returns
  the same kind of reader.
- `FileReader` (child of Reader) and `FileWriter` (child of Writer) are the
  readers and writers for a File. They have no static `Create`; `File.GetReader()`
  and `File.GetWriter()` make them.
- `FileSystemReader` (child of Reader) reads the bytes of a file system. It has
  no static `Create`; `FileSystem.GetReader()` makes it. There is no writer for
  a file system.

`Writer` is the base class for sequential writers, the mirror of Reader. It
keeps a position that starts at 0. `GetPosition()` returns that position.
`SetPosition(index)` puts the position at `index` and returns the writer
(`this`). `Skip(length)` moves the position forward by `length` bytes without
writing them and returns the writer (`this`). A position from 0 to the end of
the source is valid; a negative position, a position past the end, or a skip
past the end returns an Error object, and the position does not change.
`WriteByte(value)` writes one byte (a value from 0 to 255) at the position and
moves the position forward by 1. `WriteArray(bytes)` writes all bytes of a
ByteArray (or a Span of one) and moves the position forward by the count. Both
methods return the writer (`this`), so a chain can continue. A write that goes
past the end returns an Error object, and the position does not change. Each
source has its own writer class, made by a static `Create` method:

- `ArrayWriter.Create(array)` writes the bytes of an Array in index order, with
  the same per-element rules as `ArrayReader`. It writes only inside the current
  size (`GetSize()`). A StringArray or ObjectArray returns an Error from `Create`.
- `ListWriter.Create(list)` writes a List the same way, and only inside the
  current size (`GetSize()`).
- `StorageWriter.Create(device)` writes the device from block 0, byte 0, and
  goes on across blocks in order, using `WriteBlock`.
- `MemoryWriter.Create()` writes system memory from address 0 upward. It is a
  live view, like `System.GetMemory()`. `MemoryByteArray.GetWriter()` returns
  the same kind of writer.

`File.GetReader()` returns a FileReader, and `File.GetWriter()` returns a
FileWriter. Position 0 is the first byte of the file. Reads and writes move
through the file in order, the same way as the other readers and writers. For a
file, a write at the end of the file adds bytes and the file grows; a write at a
position greater than the current file size returns an Error object.

`System.GetMemory()` returns one `MemoryByteArray` object. It is a live view of
system memory: byte 0 is address 0, the last byte is the top address, and
`Get(index)` always returns the current byte at that address, and `Set(index,
value)` writes the byte at that address. When memory changes, for example while
a timer runs or after a screen write, the next `Get` returns the new value.
`GetReader()` returns a `MemoryReader` and `GetWriter()` returns a
`MemoryWriter` for the same memory. A Span of a MemoryByteArray is a live view too. On the
Commodore 64 the view has 65536 bytes. On machines with memory protection
(Linux and Windows), it covers the memory that belongs to the operating system
program, and the port may read each address in a different way to keep the view
live.

`System.Shutdown()` turns off the machine, if the platform supports software
shutdown. Then it never returns. If the platform does not support it, the
method changes nothing and returns an Error object, with the message
`System.Shutdown is not supported on this platform`. The console shows it as
`error: System.Shutdown is not supported on this platform`.

`Error` objects come only from methods and from the evaluator in version 0.
`GetMessage()` returns the text without the prefix (for example
`Integer8 overflow in Add`). `ToString()` returns the one line the console
shows: `error: ` followed by `GetMessage()`. The console calls `ToString()` itself
whenever a method returns an Error, and writes that line.

`System.Reset()` restarts the machine, if the platform supports software reset.
Then it never returns. If the platform does not support it, the method changes
nothing, returns the System class, and the shell continues. A machine with a
reset function uses it. A port that cannot reset the machine hardware counts as
supporting reset if it restarts the operating system program itself.

The `Console` class is a thin wrapper over `ConsoleWrite` and `OnInput`. It
has no predefined object; `Console.Print` and the other static methods are the
entry points.

For older hardware without graphics support, `Console.GetRenderer()` returns a
`ConsoleRenderer`. It is a child of `Renderer` and draws character-level
"pixels": each pixel is one character cell, drawn as a solid block in the given
color. Coordinates are character columns and rows, with (0, 0) at the top left
of the console screen. The color range is the console's own color range. It has
the same line, rectangle, fill, and pixel methods as any Renderer, and the same
out-of-range rules. When a display has a `GraphicsDevice`, use its renderer for
real pixels instead.

`Image` holds a picture in memory. `Image.Create(width, height)` returns a new
Image of that size with all pixels set to color 0. `GetWidth()` and
`GetHeight()` return that size; they cannot change. Image colors are values from
0 to 255, the same on every platform. `Image.GetRenderer()` returns an
`ImageRenderer`, a child of `Renderer` that draws into the image instead of a
screen. It works the same way as the other renderers: pixel drawing, lines,
rectangles, fills, and `DrawImage`, with (0, 0) at the top left pixel of the
image. The color range of an image is 0 to 255.

`System.GetDevices()` also returns one or more `AudioDevice` objects, one for
each sound device that can play audio. Its `GetKind()` is "audio". Examples of
child classes are `SidAudioDevice` for the SID chip in the Commodore 64 and
`SoundBlasterAudioDevice` for a Sound Blaster card.

An audio device plays `AudioClip` objects. `Play(clip)` starts playing the clip
and returns the device. A new `Play` stops the clip that is playing first.
`Play` never returns an Error object: if the clip differs from what the device
supports, the device converts the audio at run time. It converts the sample
size, the channel count, and the sample rate to its own values. `Stop()` stops
the clip that is playing and returns the device.

An `AudioClip` holds sound data for one or more channels. There are three clip
classes, by sample size: `AudioClip8` (signed 8-bit samples), `AudioClip16`
(signed 16-bit samples), and `AudioClip32` (signed 32-bit samples). All samples
are signed. The three classes are the same in every other way.
`Create(channelCount, sampleCount, sampleRate)` returns a new clip with that
many channels and samples, all set to silence (sample 0). The sample rate is in
samples per second for each channel. The sample range is the range of the
signed integer of that size, the same on every platform: -128 to 127 for
`AudioClip8`, -32768 to 32767 for `AudioClip16`, and -2147483648 to 2147483647
for `AudioClip32`. A sample value outside the range returns an Error object.
`GetChannelCount()`, `GetSampleCount()`, and `GetSampleRate()` return the values
given to `Create`. `GetSample(channel, index)` returns the sample at that index
in that channel, with channels and indexes counting from 0. `SetSample(channel,
index, value)` writes the sample and returns the clip. A channel or index
outside the range returns an Error object.

`System.GetNetworkDevices()` returns one `NetworkDevice` object for each
Ethernet or Wireless Ethernet adapter. Its `GetKind()` is "network". A
NetworkDevice has a hardware address (a MAC address), returned by
`GetHardwareAddress()` as a `ByteArray` of 6 bytes, for example the bytes 0x00,
0x1A, 0x2B, 0x3C, 0x4D, 0x5E. Its `GetName()` gives the name of the adapter: the
model, the manufacturer, and other details. Wired and wireless adapters are the
same class and have the same methods.

Every NetworkDevice has promiscuous mode. When the mode is off, a connection
receives only the packets for its own network. `EnablePromiscuousMode()` turns
the mode on. Each open connection on the adapter then also receives all other
packets on the network, including packets for other systems. The method returns
the device. `DisablePromiscuousMode()` turns the mode off and returns the
device. The mode is off at start. Turning the mode on when it is already on, or
off when it is already off, does nothing and returns the device.

`GetNetworks()` returns an ObjectList of `Network` objects: the networks that
the adapter can connect to now. A wireless adapter lists the wireless networks
in range. A wired adapter lists the physical network on its link, and also each
virtual network that the link offers; each virtual network is a separate
Network. Each Network has `GetName()` (the network name), `GetSignalStrength()`
(a value from 0 to 100, where 100 is the strongest signal; a wired network
gives 100), and `GetVirtualNetworkId()` (the virtual network identifier: 0 for a
wireless network or the physical wired network, and 1 to 4094 for a virtual
network).

`Connect(network, password)` connects the adapter to that Network and returns a
`NetworkConnection` object. The password is a String; for an open wireless
network, for a wired network, and for a virtual network, pass `null`. If the network is
not in the list from `GetNetworks()`, or the password is not correct, `Connect`
returns an Error object and no connection is made. An adapter can have more
than one connection at the same time, but only one to each network.

A `NetworkConnection` sends and receives Ethernet packets. `Send(packet)` sends
one packet and returns the connection. The packet is a ByteArray holding one
complete Ethernet frame: the destination address, the source address, the
type, and the data. An empty packet or a packet larger than 1518 bytes returns
an Error object. `Receive()` returns the next packet that arrived on the
connection, as a ByteArray holding one complete Ethernet frame; if no packet is
waiting, it returns `null`. `Close()` closes the connection and returns the
connection. A `Send` or `Receive` on a closed connection returns an Error object.

`GetInternetConnection()` returns an `InternetConnection` object for the
connection: a path to the Internet through the network. The network gives the
addresses by DHCP when the connection is made. If the network has no Internet
connection, or gives no address, `GetInternetConnection()` returns an Error
object. An `InternetConnection` is not a `NetworkConnection`. Its
`GetNetworkConnection()` method returns the `NetworkConnection` that it is
attached to. An InternetConnection has four address methods: `GetIPAddress4()` (the
address of this system, as an IPAddress object of 4 bytes), `GetIPAddress6()`
(the address of this system, an IPAddress object of 6 bytes),
`GetGatewayAddress4()` (the gateway address, an IPAddress object of 4 bytes),
`GetGatewayAddress6()` (the gateway address, an IPAddress object of 6 bytes),
and `GetDnsAddress()` (the DNS server address, an IPAddress object of 4 bytes).
If DHCP gives no DNS server address, `GetDnsAddress()` returns an Error
object.

An `IPAddress` holds one IP address, of 4 or 6 bytes. Its `ToString()` returns
the address as text: for 4 bytes, the four numbers with a dot between, for
example "192.168.1.10"; for 6 bytes, the six bytes as two hexadecimal digits
with a colon between, for example "20:01:0D:B8:00:00". `GetBytes()` returns the
bytes of the address as a ByteArray. `IPAddress.Create(bytes)` makes an
IPAddress from a ByteArray of 4 or 6 bytes; another size returns an Error
object.

An `InternetPacket` holds one Internet packet. `InternetPacket.Create(sourceAddress,
destinationAddress, data)` makes a packet. Each address is an IPAddress
object: 4 bytes for a type 4 address, 6 bytes for a type 6 address. The data is
a ByteArray with the data bytes of the packet. Missing data, or data larger
than 65507 bytes, returns an Error object. A packet has `GetSourceAddress()`
and `GetDestinationAddress()` (each an IPAddress object) and `GetData()` (a
ByteArray).

InternetPacket has two child classes: `TcpPacket` and `UdpPacket`. A TcpPacket
is a packet of the Transmission Control Protocol. A UdpPacket is a packet of
the User Datagram Protocol. Both have the same methods as InternetPacket, and
two more: `GetSourcePort()` and `GetDestinationPort()`. A port number is an
Integer16 from 0 to 65535. `Create` with a port number outside 0 to 65535
returns an Error object. `Receive()` returns a TcpPacket or a UdpPacket, as
the received packet is; `Send` takes any InternetPacket, including a TcpPacket
or a UdpPacket.

`Send(packet)` sends one InternetPacket through the gateway and returns the
connection. `Receive()` returns the next InternetPacket that arrived for this
system; if no packet is waiting, it returns `null`. `GetAddress(name)` looks up
the IP address of a host name (a String) and returns it as an IPAddress object.
If the name is not found, it returns an Error object. An
`InternetConnection`
stops work when its `NetworkConnection` is closed: `Send` and `Receive` then
return an Error object.

## 7. Porting constraints

### Commodore 64 (8-bit)

- Processor: 6510 at about 1 MHz. Memory: 64 KB total.
- Boot: two builds are made: a cartridge image and a PRG loader program for
  disk. Both start with the same core. In both, the first instruction of the
  entry point turns off the BASIC and KERNAL read-only memories by clearing
  their bits in the memory control register at address 1. It then installs its own interrupt and reset vectors in
  random-access memory and sets up its own stack, screen, and timer. From that
  point on, the two read-only memories are off and never run again.
- No KERNAL or BASIC calls: the port must not call any routine in either
  read-only memory. All functions are written in software in the port:
  screen output through the video chip registers and screen memory, keyboard
  scanning through the input chips, disk access through the serial bus on the
  input chips, and time through the interval timers.
- Memory: turning off the two read-only memories uncovers about 16 KB of
  random-access memory under them (at $A000-$BFFF and $E000-$FFFF). That gives
  about 50 KB for the operating system, heap, and programs, minus the screen
  memory and the port's own tables.
- Integers: Integer8 and Integer16 use the 6502's own 8-bit and 16-bit
  instructions. Integer32 and Integer64 use software routines: they give the
  same results, but they are much slower. Keep them out of the core path.
- Strings: byte arrays with a separate length field (no 0 terminator needed).
- Screen: the Commodore 64 line is 40 characters wide. The port writes each
  ASCII character as the matching screen code and scrolls when needed by
  moving screen memory and clearing the new line. Only ASCII characters appear
  on screen in version 0.
- Input: the port scans the keyboard matrix and translates key codes to
  carriage return, delete, tab, or an ASCII character, then calls `OnInput`.
  No automatic echo.
- Disk: the port talks to the 1541 drive itself over the serial bus, using
  the input chip lines for clock, data, attention, and clock in. The File class
  sits on top of these routines.
- Power: the Commodore 64 cannot switch itself off, so `System.Shutdown()`
  changes nothing and returns an Error object. The console shows
  `error: System.Shutdown is not supported on this platform`. `System.Reset()`
  cannot trigger the hardware reset line; it restarts the operating system by
  jumping to its own entry point and starting fresh.
- Target budgets for the Commodore 64 build: core code plus heap fits inside
  the memory above; a simple command like `Console.PrintLine("hi")` answers in
  well under half a second.

### Bare-metal x86 family (8086, 286, 386, x86-64)

- No operating system underneath. Each port boots from a boot sector or a raw
  image in read-only memory or a disk image, sets up its own interrupt
  handlers, stack, and memory, and runs the core on top.
- Firmware may load the image at boot. After the operating system starts, the
  port makes no firmware calls and uses its own handlers and drivers:
  screen: text output into the video text buffer (for example $B8000 in color
  text mode); keyboard: the keyboard controller; timer: the interval timer
  channel 0; disk: the port's own driver for the disk controller.
- Integer widths follow the mode: 8086 and 286 use 16-bit real mode
  (Integer16 is native, Integer32 and Integer64 are software); 386 uses
  32-bit protected mode with flat memory (Integer32 is native); x86-64 uses
  64-bit long mode (Integer64 is native).
- Byte order: the 6502 and x86 store the low byte first, so object layout and
  integer storage are the same on both. A later port to a machine that stores
  the high byte first must still give the same results from the integer
  classes.

### Raspberry Pi (all models)

- First implementations: Pi 1 and Pi 4. The Pico and Pico 2 microcontrollers
  are a later addition.
- Models and processors: Raspberry Pi 1 and Zero (ARM11, ARMv6, 32-bit only),
  Pi 2 (Cortex-A7, ARMv7, 32-bit), Pi 3, Zero 2 W, and Pi 4 (Cortex-A53 and
  Cortex-A72, ARMv8, 32-bit or 64-bit), Pi 5 (Cortex-A76, ARMv8, 64-bit). All
  are little-endian. Integer8, Integer16, and Integer32 are native everywhere;
  Integer64 is native in 64-bit mode and a software routine in 32-bit mode.
- Boot: the firmware on the SD card loads the port's raw kernel image and
  starts it. After that, the port makes no firmware calls. It sets up its own
  exception vectors, stack, and memory, and replaces the firmware handler
  tables.
- Each model has its own platform layer because the peripheral layout differs
  between chip families (Pi 1 to Pi 3, Pi 4, Pi 5). The core and the classes
  are the same on every model.
- Console: the serial port (UART) for output and input in version 0, set to a
  fixed speed (for example 115200 baud). Screen output through the
  framebuffer and keyboard input through the USB controller come later, model
  by model.
- Storage: the SD card controller, driven directly by the port, for the File
  class. Timer: the system timer for `Clock.Ticks()`. Power: `System.Shutdown()`
  and `System.Reset()` use the board's power management chip where that is
  possible for the model; otherwise they follow the general rule in section 6.

## 8. Milestones

1. Commodore 64 port in 6502 assembly, as a cartridge image and as a PRG
   loader: platform layer, core, object system, shell, the classes in section
   6, and a small test script that runs at startup. This port is the reference
   for behavior.
2. Linux x86-64 port in assembly: the same startup test script must produce the
   same text.
3. Windows x64 port in assembly.
4. Bare-metal ports in assembly: 8086, 286 (16-bit real mode), 386 (32-bit
   protected mode), and x86-64 (64-bit long mode). Each must run the same
   startup test script and produce the same text.
5. Raspberry Pi ports in assembly. First: Pi 1 (ARMv6, 32-bit) and Pi 4
   (ARMv8, 32-bit and 64-bit). Then the other single-board models: Zero,
   Zero 2 W, Pi 2, Pi 3, and Pi 5. Pico microcontrollers come later. Each
   model must run the same startup test script and produce the same text.
6. Later: another 8-bit port (Apple II, VIC-20, or similar) to prove the
   platform layer is complete and small; portable executable format; new
   classes as needed.

## 9. Open questions

- Garbage collection: mark-and-sweep or a no-free pool for the first
  Commodore 64 build.
- Whether user-defined classes are in version 0 or version 1.
- Backspace behavior on screens without a left-cursor key: the core can do it
  with `ConsoleWrite` alone (write carriage return then the line again), at a
  speed cost on the Commodore 64.
- Shared assembly conventions: one set of names and macros (for example, object
  header layout constants and error codes) that every port copies into its own
  include file.
- Unsigned integer classes (UnsignedInteger8, UnsignedInteger16, and so on) in
  version 0 or later.
- Which graphics devices and renderers each port provides in version 0 (for
  example, whether Linux and Windows have a graphics device in version 0).
- Which file system classes each port must support in version 0 (for example,
  CommodoreFileSystem on the Commodore 64, FatFileSystem on the Raspberry Pi,
  and ExtFileSystem on Linux), and whether block sizes and partition rules are
  fixed per class.
- The order of the remaining Raspberry Pi models after Pi 1 and Pi 4.
- On the Raspberry Pi, whether the console in version 0 is the serial port
  only, or the screen and USB keyboard for a model before moving to the next.
