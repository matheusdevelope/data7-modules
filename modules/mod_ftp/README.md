# mod_ftp

Engine-agnostic FTP client module for **Data7 Basic** with binary-safe streaming transfers, recursive directory synchronization, progress reporting, cooperative cancellation, and swappable transport engines.

---

## Architecture

`mod_ftp` separates **what FTP operations do** (core domain, services, chunk pump, progress tracker, local I/O, and facade) from **how bytes and commands cross the wire** (`FtpEngine` implementations under `src/engines/<engine>/`):

- **Core** (`src/contracts`, `src/core`, `src/config`, `src/domain`, `src/local`, `src/transfer`, `src/session`, `src/services`, `src/client`, `src/tests`) **never** imports any namespace from `src/engines/`.
- **Engines** (`src/engines/wininet/`, and any future engine such as `curl`, `libssh2`, or raw sockets) inherit `FtpEngine`, declare their `FtpEngineCapabilities`, map native errors to `FtpErrorKind`, and import only core contracts/domain types.
- **Composition happens exclusively at the point of use** (`New FtpClient(cfg, New FtpWinInetEngine())`). Removing `src/engines/<engine>/` and its import in the composition root leaves the entire core compiling cleanly.

### Folder Layout

```text
src/
  Principal.bas                 # Composition root & test runner
  contracts/                    # Engine boundary (FtpEngine, FtpBuffer, FtpByteSource/Sink, FtpException, FtpErrorInfo)
  core/                         # Enums, FtpPath, FtpInt64, FtpClock, FtpProgressDel, FtpTransferControl
  config/                       # FtpConnectionConfig, FtpTransferOptions, FtpListOptions, FtpVerifyOptions
  domain/                       # FtpItem, FtpItemList, FtpTransferProgress, FtpTransferResult, FtpTransferReport, FtpTransferPlan, FtpVerifyResult
  local/                        # FtpLocalFileSystem, FtpWin32LocalFileSystem, FtpLocalFileSource/Sink, FtpKernel32
  transfer/                     # FtpChunkPump, FtpProgressTracker, FtpMemorySource/Sink
  session/                      # FtpSession
  services/                     # FtpListingService, FtpDirectoryService, FtpFileService, FtpTransferService, FtpVerifyService, FtpFolderTransferService
  client/                       # FtpClient facade
  tests/                        # FtpFakeEngine, FtpMemoryLocalFileSystem, FtpEngineContract, FtpCoreTests
  engines/
    wininet/                    # Concrete WinINet engine (wininet.dll), README.md, unit & live tests
```

---

## Dependencies

Declared in `data7.json`:

- `mod_tobject` (`TTObject`)
- `mod_tenum` (`TEnum`)
- `mod_tlist` (`TTList<T>`)
- `mod_io` (`TFile`, `TDirectory`, `TPath`)
- `mod_logger`

---

## Quick Start

### Basic Connect, Directory, Upload, Download, List

```vb
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_result
Imports ftp_item_list
Imports ftp_client
Imports ftp_wininet_engine

Dim cfg As New FtpConnectionConfig("ftp.example.com", "myuser", "secret", 21)
cfg.Passive = True

' FtpClient takes ownership of cfg and the engine instance.
Dim client As New FtpClient(cfg, New FtpWinInetEngine())
client.Connect()

client.MakeDirectory("/exports/2026/12")

Dim upRes As FtpTransferResult = client.Upload("C:\out\report.pdf", "/exports/2026/12/report.pdf", Null)
upRes.Free()

Dim items As FtpItemList = client.ListDirectory("/exports/2026/12", "*.pdf")
print("Remote PDFs: " & CStr(items.Count()))
items.Free()

Dim downRes As FtpTransferResult = client.Download("/exports/2026/12/report.pdf", "C:\in\report.pdf", Null)
downRes.Free()

client.Disconnect()
client.Free()
```

### Progress Reporting and Cooperative Cancellation

```vb
Imports ftp_enums
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_control
Imports ftp_transfer_progress
Imports ftp_transfer_report
Imports ftp_client
Imports ftp_wininet_engine

Class SyncWorker
   Private _control As FtpTransferControl

   Sub OnTransferProgress(pProgress As FtpTransferProgress)
      ' Read pProgress fields directly; do NOT store or Free() pProgress.
      print(pProgress.ToString())
      If pProgress.OverallPercent >= 80 Then
         ' Example cooperative cancellation:
         ' me._control.RequestCancel()
      End If
   End Sub

   Sub RunSync()
      me._control = New FtpTransferControl()

      Dim opts As New FtpTransferOptions()
      opts.ChunkSize = 65536
      opts.Overwrite = FtpOverwritePolicy.Overwrite()
      opts.ProgressIntervalMs = 200
      opts.PumpMessages = True
      opts.OnProgress = me.OnTransferProgress
      opts.Control = me._control

      Dim cfg As New FtpConnectionConfig("127.0.0.1", "ftptest", "ftptest123", 2121)
      Dim client As New FtpClient(cfg, New FtpWinInetEngine())
      client.Connect()

      Dim report As FtpTransferReport = client.UploadFolder("C:\Backup\Input", "/remote/backup", opts, "*", True)
      print("Uploaded files: " & CStr(report.CompletedCount()) & ", bytes: " & report.TotalBytes().ToString())

      report.Free()
      client.Disconnect()
      client.Free()
      opts.Free()
      me._control.Free()
   End Sub
End Class
```

### Pause, Resume and Automatic Retries

- **Pause / continue** (streaming engines): `control.RequestPause()` holds the transfer at the next chunk boundary with the connection open; `control.RequestContinue()` releases it. While paused the transfer keeps emitting progress with `IsPaused = True` every `ProgressIntervalMs` (and pumps messages when `PumpMessages = True`), so the delegate or the UI can continue or cancel. `RequestCancel()` also ends a pause. Servers drop idle data connections after their own timeout (ProFTPD `TimeoutStalled`); combine long pauses with `MaxRetries`.
- **Stop now, resume later**: cancel (or lose the process), then run the same `Upload`/`Download` again with `ResumePartial = True`. Uploads continue from the remote size (`REST` + `STOR`), downloads from the local size (`REST` + `RETR`). If the server refuses the offset, the transfer restarts from zero automatically.
- **Automatic retries**: `MaxRetries > 0` reconnects after transient failures and continues from the destination size. Folder transfers apply it per file.

```vb
Dim opts As New FtpTransferOptions()
opts.ResumePartial = True
opts.MaxRetries = 5
opts.RetryDelayMs = 5000
opts.Control = me._control          ' me._control.RequestPause() / RequestContinue() / RequestCancel()
Dim result As FtpTransferResult = client.Upload("D:\Backups\big.zip", "/backups/big.zip", opts)
print("resumed from " & result.ResumedFrom.ToString() & " after " & CStr(result.Attempts) & " attempt(s)")
result.Free()
```

### Integrity Check Without Hashes (`Verify`)

Plain FTP has no standard checksum command (`XSHA256`, `XMD5`, `HASH` exist only on some servers), so `client.Verify` checks the upload **without downloading it** and **without any server support beyond `SIZE`/`LIST` and `REST`**:

1. Compares the remote size with the local size (a difference is reported immediately).
2. Reads a few byte windows back from the server (`REST` + `RETR`, closed right after the window) and compares them byte by byte with the same ranges of the local file: the first and last `SampleSize` bytes, `SampleCount - 2` evenly spaced windows in between, and one window centered on each offset added with `AddOffset` or `AddSeamsOf(result)` (covers both the initial resume offset and every retry seam).
3. Files up to `SampleSize * SampleCount` bytes are compared entirely (`CoversWholeFile = True`).

Reading 8 windows of 64 KB costs about 512 KB of traffic, whatever the file size.

```vb
Dim result As FtpTransferResult = client.Upload("D:\Backups\big.zip", "/backups/big.zip", opts)
Dim vopts As New FtpVerifyOptions()
vopts.SampleSize = 1048576                 ' 1 MB windows
vopts.SampleCount = 16
vopts.AddSeamsOf(result)                   ' initial resume + every retry seam
Dim verdict As FtpVerifyResult = client.Verify("D:\Backups\big.zip", "/backups/big.zip", vopts)
If Not verdict.Matches Then
   print("Corrupted at byte " & verdict.MismatchOffset.ToString() & ": " & verdict.Reason)
End If
verdict.Free()
vopts.Free()
result.Free()
```

What a match means: **no difference in the compared ranges**. It catches truncated or partial files, wrong sizes, a corrupted start/end and corruption around the offsets you add, but a few damaged bytes in an unsampled gap are not seen. Read `CoversWholeFile` (every byte compared) and `LimitedByEngine` (the server refused `REST`, so only the first window was compared). Engines without streaming throw `NotSupported` when the sizes match; the size comparison itself works everywhere.

---

## Public API Reference

### `FtpClient` (`Imports ftp_client`)

Main entry point. Composes `FtpSession` and all domain services over an injected `FtpEngine` and `FtpLocalFileSystem`.

- **Constructors**
  - `New(pConfig As FtpConnectionConfig, pEngine As FtpEngine)` — uses `FtpWin32LocalFileSystem` by default.
  - `New(pConfig As FtpConnectionConfig, pEngine As FtpEngine, pLocalFs As FtpLocalFileSystem)` — custom local file system (e.g., `FtpMemoryLocalFileSystem` in tests).
- **Connection**
  - `Connect()`
  - `Disconnect()`
  - `IsConnected() As Boolean`
  - `EngineName() As String`
  - `Capabilities() As FtpEngineCapabilities`
- **Directories**
  - `CurrentDirectory() As String`
  - `ChangeDirectory(pPath As String)`
  - `MakeDirectory(pPath As String) As Integer` — creates missing parent segments recursively; returns count created.
  - `RemoveDirectory(pPath As String, pRecursive As Boolean = False)` — when `pRecursive = True`, deletes nested files and subdirectories bottom-up.
  - `DirectoryExists(pPath As String) As Boolean`
- **Files**
  - `FileExists(pPath As String) As Boolean`
  - `Find(pPath As String) As FtpItem` — returns caller-owned `FtpItem` or `Null`.
  - `FileSize(pPath As String) As Int64` — falls back to parent directory listing when the engine lacks direct `SIZE`.
  - `DeleteFile(pPath As String)`
  - `Rename(pFromPath As String, pToPath As String)`
- **Listings**
  - `ListDirectory(pPath As String, pPattern As String = "*") As FtpItemList` — caller owns returned list.
  - `Search(pPath As String, pOptions As FtpListOptions) As FtpItemList` — recursive/filtered search (`pOptions` may be `Null`). Caller owns returned list.
- **Transfers**
  - `Upload(pLocalPath As String, pRemotePath As String, pOptions As FtpTransferOptions) As FtpTransferResult`
  - `Download(pRemotePath As String, pLocalPath As String, pOptions As FtpTransferOptions) As FtpTransferResult`
  - `UploadFolder(pLocalRoot As String, pRemoteRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport`
  - `DownloadFolder(pRemoteRoot As String, pLocalRoot As String, pOptions As FtpTransferOptions, pPattern As String = "*", pRecursive As Boolean = True) As FtpTransferReport`
- **Integrity**
  - `Verify(pLocalPath As String, pRemotePath As String, pOptions As FtpVerifyOptions) As FtpVerifyResult` — sampling comparison without hashes or downloads (`pOptions` may be `Null`). Caller owns the result.
- **Service Accessors** (borrowed references — do **not** `Free()` them):
  - `Config()`, `Session()`, `Listing()`, `Directories()`, `Files()`, `Transfers()`, `Verifier()`, `Folders()`

---

### Configuration & Options

#### `FtpConnectionConfig` (`Imports ftp_connection_config`)

| Field | Type | Default | Description |
|---|---|---|---|
| `Host` | `String` | `""` | Server host name or IP address (required). |
| `Port` | `Integer` | `21` | TCP port (`1..65535`). |
| `UserName` | `String` | `""` | Login user (`""` or `"anonymous"` is treated as anonymous). |
| `Password` | `String` | `""` | Login password (masked in `ToString()`). |
| `Passive` | `Boolean` | `True` | Passive (`PASV`) vs active (`PORT`) data mode. |
| `Security` | `FtpSecurityMode` | `Plain()` | `Plain()`, `ExplicitTls()`, or `ImplicitTls()`. |
| `ConnectTimeoutMs` | `Long` | `30000` | Connect timeout in milliseconds. |
| `SendTimeoutMs` | `Long` | `60000` | Send timeout in milliseconds. |
| `ReceiveTimeoutMs` | `Long` | `60000` | Receive timeout in milliseconds. |
| `InitialDirectory` | `String` | `""` | Remote path entered right after `Connect()` when non-empty. |

#### `FtpTransferOptions` (`Imports ftp_transfer_options`)

| Field | Type | Default | Description |
|---|---|---|---|
| `Mode` | `FtpTransferMode` | `Binary()` | `Binary()` or `Ascii()`. |
| `ChunkSize` | `Long` | `65536` | Streaming buffer size (`1024..268435456`); starting size when `AdaptiveChunk` is on. |
| `AdaptiveChunk` | `Boolean` | `False` | Resizes the chunk after each measurement window so one chunk takes about `ChunkTargetMs` at the measured rate (grows/shrinks at most 2x per window, 4 KB aligned). |
| `MinChunkSize` | `Long` | `65536` | Lower bound for adaptive sizing (`1024..268435456`). |
| `MaxChunkSize` | `Long` | `16777216` | Upper bound for adaptive sizing. The default is conservative (16 MB); raise it explicitly up to `FtpTransferOptions.HardMaxChunkSize()` (256 MB). |
| `ChunkTargetMs` | `Long` | `250` | Target time per chunk and measurement window length for adaptive sizing (`50..10000`). |
| `Overwrite` | `FtpOverwritePolicy` | `Overwrite()` | `Overwrite()`, `Skip()`, or `Reject()` (`AlreadyExists`). |
| `OnProgress` | `FtpProgressDel` | `Null` | Progress callback `Sub(pProgress As FtpTransferProgress)`. |
| `Control` | `FtpTransferControl` | `Null` | Cooperative cancel/pause token (not owned by options). |
| `ProgressIntervalMs` | `Long` | `200` | Minimum ms between intermediate callbacks (initial & final always fire). |
| `PumpMessages` | `Boolean` | `False` | Calls `Forms.ProcessMessages` between chunks when `True`. |
| `EnsureLocalDirectory` | `Boolean` | `True` | Creates local parent directories before downloading. |
| `EnsureRemoteDirectory` | `Boolean` | `True` | Creates remote parent directories before uploading. |
| `DeletePartialOnFailure` | `Boolean` | `True` | Deletes partial destination file on failure or cancellation. Ignored (the partial is kept) when `ResumePartial` is `True`. |
| `ResumePartial` | `Boolean` | `False` | Continues from the destination's current size when it is a smaller partial copy (binary mode, engines with `SupportsResume`). A destination with the source's size counts as done (`Completed`, `Attempts = 0`); a larger one follows `Overwrite`. |
| `MaxRetries` | `Integer` | `0` | Extra attempts after `ConnectionFailed`, `Timeout`, `TransferFailed` or `NotConnected` (`0..100`). Each retry waits `RetryDelayMs`, reconnects (restoring the current remote directory) and continues from the bytes already at the destination (from zero when the engine cannot resume). |
| `RetryDelayMs` | `Long` | `2000` | Wait before each retry (`0..600000`); cancellation is honored during the wait. |
| `ContinueOnError` | `Boolean` | `False` | Records per-file failures in `FtpTransferReport` instead of aborting folder transfers. |

#### `FtpVerifyOptions` (`Imports ftp_verify_options`)

| Member | Type | Default | Description |
|---|---|---|---|
| `SampleSize` | `Long` | `65536` | Bytes compared per window (`1..16777216`). |
| `SampleCount` | `Integer` | `8` | Windows read in total, head and tail included (`1..1024`; `1` = head only). |
| `AddOffset(pOffset As Int64)` | `Sub` | none | Adds a window centered on `pOffset` (clamped inside the file). `OffsetCount()` / `OffsetAt(i)` read them back. |
| `AddSeamsOf(pResult As FtpTransferResult)` | `Sub` | none | Adds one window per seam recorded in `pResult` (initial resume and every retry; `Null` is ignored). |

#### `FtpListOptions` (`Imports ftp_list_options`)

| Field | Type | Default | Description |
|---|---|---|---|
| `Pattern` | `String` | `"*"` | Case-insensitive wildcard (`*`, `?`) matched against file names. |
| `IncludeFiles` | `Boolean` | `True` | Include file entries in results. |
| `IncludeDirectories` | `Boolean` | `True` | Include directory entries in results. |
| `Recursive` | `Boolean` | `False` | Traverse subdirectories recursively. |
| `MaxDepth` | `Integer` | `-1` | Maximum recursion depth (`-1` = unlimited, `0` = root directory only). |

---

### Domain Models & Error Handling

- **`FtpItem`** (`Imports ftp_item`): `Name`, `FullPath`, `Kind` (`FtpItemKind.File()` / `Directory()`), `Size As Int64`, `ModifiedAt As TDateTime`, `HasModifiedAt As Boolean`, `IsFile()`, `IsDirectory()`.
- **`FtpItemList`** (`Imports ftp_item_list`): `Count()`, `ItemAt(index)`, `FindByName(name)`, `FilesOnly()`, `DirectoriesOnly()`, `TotalSize()`.
- **`FtpTransferProgress`** (`Imports ftp_transfer_progress`): `Direction`, `LocalPath`, `RemotePath`, `FileName`, `Transferred`, `Total`, `Percent`, `BytesPerSecond`, `ElapsedMs`, `EtaSeconds`, `FileIndex`, `FileCount`, `OverallTransferred`, `OverallTotal`, `OverallPercent`, `IsFinal`, `ChunkSize` (chunk in use, changes over time with `AdaptiveChunk`), `IsPaused` (rate `0`, ETA `-1` while paused), `Attempt` (1-based, above 1 after a retry). `Transferred` includes resumed bytes; `BytesPerSecond` measures only the current attempt since the last pause.
- **`FtpTransferResult`** (`Imports ftp_transfer_result`): `Status` (`Completed`, `Cancelled`, `Skipped`, `Failed`), `Direction`, `LocalPath`, `RemotePath`, `BytesTransferred` (bytes at the destination, resumed bytes included), `TotalBytes`, `ElapsedMs`, `ErrorMessage`, `ErrorKind`, `ResumedFrom` (bytes already at the destination when the transfer started), `Attempts`, `SeamCount()` / `SeamAt(index)` / `SeamsText()` (every byte offset where the destination was continued — initial resume and retries, cleared if a retry rewrites from byte `0`), plus `IsCompleted()`, `IsCancelled()`, `IsSkipped()`, `IsFailed()`.
- **`FtpVerifyResult`** (`Imports ftp_verify_result`): `Matches` (no difference found in the compared ranges), `LocalSize`, `RemoteSize`, `SamplesChecked`, `BytesCompared`, `CoversWholeFile`, `LimitedByEngine`, `MismatchOffset` (`-1` when none), `Reason`, `ElapsedMs`.
- **`FtpTransferControl`** (`Imports ftp_transfer_control`): `RequestCancel()`, `CancelRequested()`, `WasCancelled()`, `RequestPause()`, `RequestContinue()`, `PauseRequested()`, `Reset()`.
- **`FtpTransferReport`** (`Imports ftp_transfer_report`): `Count()`, `ResultAt(index)`, `CompletedCount()`, `SkippedCount()`, `FailedCount()`, `CancelledCount()`, `TotalBytes()`, `DirectoriesCreated`, `ElapsedMs`, `IsSuccess()`, `WasCancelled()`.
- **`FtpException` & `FtpErrorInfo`** (`Imports ftp_exception`, `Imports ftp_error_info`, `Imports ftp_enums`):
  - Every `FtpErrorKind` value: `Unknown`, `InvalidArgument`, `NotConnected`, `ConnectionFailed`, `AuthenticationFailed`, `NotFound`, `AlreadyExists`, `PermissionDenied`, `Timeout`, `Cancelled`, `NotSupported`, `TransferFailed`, `LocalIoFailed`.
  - Classify caught exceptions safely via single-parameter helpers on `FtpErrorInfo`:
    ```vb
    Try
       client.DeleteFile("/missing.txt")
    Catch ex As Exception
       If FtpErrorInfo.KindOf(ex).IsValue(FtpErrorKind.NotFound()) Then
          print("Already gone: " & FtpErrorInfo.MessageOf(ex))
       End If
    End Try
    ```

---

## Ownership Rules

1. **`FtpClient` owns** the `FtpConnectionConfig`, `FtpEngine`, and `FtpLocalFileSystem` passed to `New(...)`. Calling `client.Free()` disposes all three — do **not** call `.Free()` on them separately.
2. **`FtpTransferOptions` and `FtpTransferControl` are owned by the caller.** `FtpTransferOptions` never frees `Control`.
3. **Return values from operations** (`FtpItem` from `Find`, `FtpItemList` from `ListDirectory`/`Search`, `FtpTransferResult` from `Upload`/`Download`, `FtpTransferReport` from `UploadFolder`/`DownloadFolder`) are **owned by the caller** and must be freed with `.Free()`.
4. **`FtpTransferProgress`** passed to `FtpProgressDel` is owned by the transfer tracker — read its fields inside the callback, never store or `Free()` it.

---

## Engines

| Engine | Folder | Streaming | Progress & Cancel | TLS (`FTPS`) | Notes |
|---|---|---|---|---|---|
| `FtpWinInetEngine` | `src/engines/wininet/` | Yes (`InternetReadFile` / `InternetWriteFile`) | Yes (per chunk) | No (`NotSupported`) | Built on Windows `wininet.dll`, UTF-8 (`65001`) path codec by default, binary-safe via `FtpBuffer`. See [`src/engines/wininet/README.md`](src/engines/wininet/README.md). |
| `FtpFakeEngine` | `src/tests/ftp_fake_engine.bas` | Configurable (`True` / `False`) | Yes | Simulated | In-memory engine for deterministic unit & contract testing without network access. |

### Adding a New Engine

1. Create `src/engines/<name>/` with exclusive one-namespace-per-file `.bas` units. Import only core namespaces (`ftp_engine`, `ftp_engine_capabilities`, `ftp_buffer`, `ftp_byte_stream`, `ftp_enums`, `ftp_exception`, etc.) — never another engine.
2. Subclass `FtpEngine`, return accurate `FtpEngineCapabilities`, and implement either streaming (`OpenRead` / `OpenWrite`) or whole-file (`UploadFile` / `DownloadFile` using `FtpTransferContext`), plus directory and file primitives. Optionally set `SupportsResume` and implement `OpenReadFrom(path, mode, offset)` / `OpenWriteFrom(path, mode, offset)`; throw `FtpException(NotSupported)` when the server refuses an offset so the core falls back to a full transfer.
3. Map native errors to `FtpErrorKind` and throw `FtpException`.
4. Validate your engine against `FtpEngineContract.Run(h, engine, localFs, "/contract_root", label)` and document engine-specific options in `src/engines/<name>/README.md`.

---

## Running Tests

- **Offline Core + WinINet Unit Tests** (always run, zero network required):
  - `FtpCoreTests.RunAll()` — path normalization, 64-bit arithmetic, binary heap buffers, error classification, streaming & whole-file transfers, recursive folder sync, and engine contract tests.
  - `FtpWinInetTests.RunAll()` — WinINet options, capability matrix, 320-byte `WIN32_FIND_DATAA` decoder (>4 GB sizes, UTF-8 names, `FILETIME`), and Win32/FTP reply error mapping.
- **Live WinINet Integration Tests** (`FtpWinInetLiveTests.RunAll()`):
  - Configured via git-ignored `ftp_live.settings` at the repository root:
    ```ini
    Enabled=true
    Host=127.0.0.1
    Port=2121
    UserName=ftptest
    Password=ftptest123
    Passive=true
    RemoteRoot=/mod_ftp_live
    ```
  - Automatically skipped when `ftp_live.settings` is absent or `Enabled=false`.
  - The live tests clean up only the subfolders they create (`<RemoteRoot>/contract` and `<RemoteRoot>/work`); `RemoteRoot` itself is kept intact.
- **Large file upload test** (`FtpWinInetLargeFileTest.RunAll()`, opt-in): runs only when `ftp_live.settings` has `LargeFile=<local path>`. It uploads the file to `<RemoteRoot>/large` printing progress lines (percent, bytes, rate, ETA, elapsed, attempt), compares the remote size with the local size and keeps the uploaded file on the server by default (`LargeKeepRemote=false` deletes it afterwards). Optional keys: `LargeChunkKB` (starting chunk, default `1024`), `LargeAdaptive` (default `true`), `LargeMinChunkKB` (default `64`), `LargeMaxChunkKB` (default `16384`), `LargeTargetMs` (default `250`), `LargeIntervalMs` (default `2000`), `LargeKeepRemote` (default `true`), `LargeResume` (default `true`), `LargeMaxRetries` (default `3`), `LargeRetryDelayMs` (default `5000`), `LargeVerify` (default `true`), `LargeVerifySampleKB` (default `1024`), `LargeVerifySamples` (default `16`). After a successful upload the test runs `client.Verify` (the resume seam is added as an extra window) and prints the result. A failed or interrupted upload keeps the partial remote file, and the next run resumes it.
