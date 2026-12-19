Imports mod_tobject
Imports ftp_enums
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_path
Imports ftp_buffer
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_control
Imports ftp_transfer_result
Imports ftp_transfer_report
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_item_list
Imports ftp_list_options
Imports ftp_client
Imports ftp_test_harness
Imports ftp_progress_hook
Imports ftp_memory_local_file_system
Imports ftp_fake_engine
Imports ftp_engine_contract
Imports ftp_verify_tests
Imports ftp_chunk_pump

Namespace ftp_core_tests

   ' Core tests: no network, no disk. Runs everything against FtpFakeEngine in streaming and whole-file modes.
   Class FtpCoreTests
      Inherits TTObject

      Shared Function RunAll() As Boolean
         Dim h As New FtpTestHarness()
         FtpCoreTests.TestPath(h)
         FtpCoreTests.TestInt64(h)
         FtpCoreTests.TestBuffer(h)
         FtpCoreTests.TestErrors(h)
         FtpCoreTests.TestConfig(h)
         FtpCoreTests.TestAdaptiveChunk(h)
         FtpCoreTests.TestClient(h, True)
         FtpCoreTests.TestClient(h, False)
         FtpCoreTests.TestResume(h)
         FtpVerifyTests.Run(h)
         FtpCoreTests.TestFolders(h, True)
         FtpCoreTests.TestFolders(h, False)
         FtpCoreTests.TestContract(h, True)
         FtpCoreTests.TestContract(h, False)
         print("FtpCoreTests: " & h.Summary())
         RunAll = h.Success()
         h.Free()
      End Function

      Shared Sub TestPath(h As FtpTestHarness)
         h.Section("FtpPath")
         h.Equal(FtpPath.Normalize(" \a\\b/c/ "), "/a/b/c", "normalize")
         h.Equal(FtpPath.Normalize("/"), "/", "normalize root")
         h.Equal(FtpPath.Combine("/a", "b.txt"), "/a/b.txt", "combine")
         h.Equal(FtpPath.Combine("/", "b"), "/b", "combine root")
         h.Equal(FtpPath.Combine("/a", "/x"), "/x", "combine absolute")
         h.Equal(FtpPath.ParentOf("/a/b.txt"), "/a", "parent")
         h.Equal(FtpPath.ParentOf("/a"), "/", "parent of root child")
         h.Equal(FtpPath.NameOf("/a/b.txt"), "b.txt", "name")
         h.Equal(FtpPath.RelativeTo("/a", "/a/b/c.txt"), "b/c.txt", "relative")
         h.Equal(FtpPath.RelativeTo("/", "/b"), "b", "relative to root")
         h.Equal(FtpPath.ToLocalRelative("b/c.txt"), "b\c.txt", "to local relative")
         h.Check(FtpPath.MatchesPattern("Backup_01.SQL", "backup_??.sql"), "pattern ?")
         h.Check(FtpPath.MatchesPattern("a.zip", "*.zip"), "pattern *")
         h.Check(Not FtpPath.MatchesPattern("a.zip.txt", "*.zip"), "pattern mismatch")
      End Sub

      Shared Sub TestInt64(h As FtpTestHarness)
         h.Section("FtpInt64")
         h.Equal(FtpInt64.FromParts(1, 0).ToString(), "4294967296", "from parts high")
         h.Equal(FtpInt64.FromParts(0, -1).ToString(), "4294967295", "from parts unsigned low")
         h.Equal(CStr(FtpInt64.Percent(FtpInt64.FromLong(50), FtpInt64.FromLong(200))), "25", "percent")
         h.Equal(CStr(FtpInt64.Percent(FtpInt64.Zero(), FtpInt64.Zero())), "0", "percent of empty")
         h.Equal(FtpInt64.Parse("5497558138880").ToString(), "5497558138880", "parse 5 TB")
         Dim nineGb As Int64 = FtpInt64.Parse("9453922163")
         h.Equal(CStr(FtpInt64.HighPart(nineGb)), "2", "high part")
         h.Equal(CStr(FtpInt64.LowPart(nineGb)), "863987571", "low part")
         h.Equal(CStr(FtpInt64.LowPart(FtpInt64.FromParts(0, -1))), "-1", "low part above 2 GB is signed")
         h.Equal(FtpInt64.FromParts(FtpInt64.HighPart(nineGb), FtpInt64.LowPart(nineGb)).ToString(), "9453922163", "split round trip")
         h.Equal(FtpInt64.FromDouble(FtpInt64.ToDouble(nineGb)).ToString(), "9453922163", "from double above 4 GB")
         h.Equal(FtpInt64.FromDouble(CDbl("2147483648")).ToString(), "2147483648", "from double at 2^31")
         h.Equal(FtpInt64.FromDouble(-5).ToString(), "0", "from double negative")
         h.Equal(FtpInt64.Fraction(nineGb, 1, 2).ToString(), "4726961081", "fraction rounds down")
         h.Equal(FtpInt64.Fraction(nineGb, 3, 3).ToString(), "9453922163", "fraction of the whole")
      End Sub

      Shared Sub TestBuffer(h As FtpTestHarness)
         h.Section("FtpBuffer")
         Dim text As FtpBuffer = FtpBuffer.FromText("ação", FtpBuffer.Utf8CodePage())
         h.Equal(CStr(text.Length), "6", "UTF-8 byte length")
         h.Equal(text.ToText(FtpBuffer.Utf8CodePage()), "ação", "UTF-8 round trip")
         text.Free()
         Dim bytes As FtpBuffer = FtpEngineContract.BinaryPayload(512)
         h.Equal(CStr(bytes.ReadByte(255)), "255", "byte 255 kept")
         h.Equal(CStr(bytes.ReadByte(256)), "0", "byte wraps")
         Dim grown As New FtpBuffer(16)
         grown.Append(bytes, bytes.Length)
         h.Check(grown.SameBytes(bytes), "append grows and copies")
         grown.Free()
         bytes.Free()
      End Sub

      Shared Sub TestErrors(h As FtpTestHarness)
         h.Section("Errors")
         Dim kindName As String = ""
         Dim isFtp As Boolean = False
         Try
            Throw New FtpException(FtpErrorKind.NotFound(), "Probe", "/x", "missing")
         Catch ex As Exception
            kindName = FtpErrorInfo.KindNameOf(ex)
            isFtp = FtpErrorInfo.IsFtpException(ex)
         End Try
         h.Equal(kindName, "NotFound", "kind from FtpException")
         h.Check(isFtp, "IsFtpException")
         Try
            Throw New Exception("plain")
         Catch exPlain As Exception
            kindName = FtpErrorInfo.KindNameOf(exPlain)
            isFtp = FtpErrorInfo.IsFtpException(exPlain)
         End Try
         h.Equal(kindName, "", "plain exception has no kind")
         h.Check(Not isFtp, "plain exception is not FtpException")
         h.Check(FtpErrorInfo.KindFromName("").IsValue(FtpErrorKind.Unknown()), "unknown kind")
      End Sub

      Shared Sub TestConfig(h As FtpTestHarness)
         h.Section("Config")
         Dim kindName As String = ""
         Dim cfg As New FtpConnectionConfig()
         Try
            cfg.Validate()
         Catch ex As Exception
            kindName = FtpErrorInfo.KindNameOf(ex)
         End Try
         h.Equal(kindName, "InvalidArgument", "host required")
         cfg.Password = "secret"
         h.Check(InStr(cfg.ToString(), "secret") = 0, "password masked")
         cfg.Free()
         Dim options As New FtpTransferOptions()
         options.ChunkSize = 10
         kindName = ""
         Try
            options.Validate()
         Catch exChunk As Exception
            kindName = FtpErrorInfo.KindNameOf(exChunk)
         End Try
         h.Equal(kindName, "InvalidArgument", "chunk size validated")
         options.ChunkSize = 65536
         options.AdaptiveChunk = True
         options.MinChunkSize = 1048576
         options.MaxChunkSize = 65536
         kindName = ""
         Try
            options.Validate()
         Catch exRange As Exception
            kindName = FtpErrorInfo.KindNameOf(exRange)
         End Try
         h.Equal(kindName, "InvalidArgument", "adaptive max below min rejected")
         options.MaxChunkSize = 16777216
         options.ChunkTargetMs = 10
         kindName = ""
         Try
            options.Validate()
         Catch exTarget As Exception
            kindName = FtpErrorInfo.KindNameOf(exTarget)
         End Try
         h.Equal(kindName, "InvalidArgument", "adaptive target time validated")
         options.ChunkTargetMs = 250
         options.MaxChunkSize = 268435456
         options.ChunkSize = 268435456
         kindName = "none"
         Try
            options.Validate()
         Catch exBig As Exception
            kindName = FtpErrorInfo.KindNameOf(exBig)
         End Try
         h.Equal(kindName, "none", "user can raise chunk limits up to 256 MB")
         options.MaxChunkSize = 268435457
         kindName = ""
         Try
            options.Validate()
         Catch exOver As Exception
            kindName = FtpErrorInfo.KindNameOf(exOver)
         End Try
         h.Equal(kindName, "InvalidArgument", "chunk limit above 256 MB rejected")
         options.MaxChunkSize = 16777216
         options.ChunkSize = 65536
         options.MaxRetries = -1
         kindName = ""
         Try
            options.Validate()
         Catch exRetries As Exception
            kindName = FtpErrorInfo.KindNameOf(exRetries)
         End Try
         h.Equal(kindName, "InvalidArgument", "negative MaxRetries rejected")
         options.MaxRetries = 3
         options.RetryDelayMs = -5
         kindName = ""
         Try
            options.Validate()
         Catch exDelay As Exception
            kindName = FtpErrorInfo.KindNameOf(exDelay)
         End Try
         h.Equal(kindName, "InvalidArgument", "negative RetryDelayMs rejected")
         options.RetryDelayMs = 2000
         options.ResumePartial = True
         h.Check(options.KeepsPartial(), "resume keeps partial destinations")
         options.Free()
      End Sub

      Shared Sub TestAdaptiveChunk(h As FtpTestHarness)
         h.Section("Adaptive chunk")
         Dim oneMb As Long = 1048576
         Dim minSize As Long = 65536
         Dim maxSize As Long = 16777216
         Dim fast As Int64 = FtpInt64.FromLong(26214400)
         h.Equal(CStr(FtpChunkPump.NextChunkSize(oneMb, fast, 1000, 250, minSize, maxSize)), "2097152", "fast link grows at most 2x")
         h.Equal(CStr(FtpChunkPump.NextChunkSize(4194304, fast, 1000, 250, minSize, maxSize)), "6553600", "settles at rate x target time")
         h.Equal(CStr(FtpChunkPump.NextChunkSize(oneMb, FtpInt64.FromLong(102400), 1000, 250, minSize, maxSize)), "524288", "slow link shrinks at most 2x")
         h.Equal(CStr(FtpChunkPump.NextChunkSize(maxSize, FtpInt64.FromLong(1073741824), 1000, 250, minSize, maxSize)), "16777216", "capped at max")
         h.Equal(CStr(FtpChunkPump.NextChunkSize(minSize, FtpInt64.FromLong(1024), 1000, 250, minSize, maxSize)), "65536", "floored at min")
         h.Equal(CStr(FtpChunkPump.NextChunkSize(oneMb, fast, 0, 250, minSize, maxSize)), "1048576", "empty window keeps size")
         h.Check(Not FtpChunkPump.WorthResizing(oneMb, 1100000), "small change ignored")
         h.Check(FtpChunkPump.WorthResizing(oneMb, 2097152), "large change applied")
      End Sub

      ' Single-file operations through FtpClient.
      Shared Sub TestClient(h As FtpTestHarness, pStreaming As Boolean)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(pStreaming)
         engine.AttachLocal(localFs)
         engine.ExpectedPassword = "secret"
         Dim cfg As New FtpConnectionConfig("fake.local", "user", "wrong")
         Dim client As New FtpClient(cfg, engine, localFs)
         h.Section("Client " & client.EngineName())
         Try
            FtpCoreTests.ClientScenario(h, client, engine, localFs, cfg)
         Catch ex As Exception
            h.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         client.Free()
      End Sub

      Shared Sub ClientScenario(h As FtpTestHarness, client As FtpClient, engine As FtpFakeEngine, localFs As FtpMemoryLocalFileSystem, cfg As FtpConnectionConfig)
         Dim kindName As String = ""
         Dim result As FtpTransferResult
         Dim entries As FtpItemList
         Dim hook As New FtpProgressHook()
         Dim cancelControl As New FtpTransferControl()
         Dim options As New FtpTransferOptions()
         Dim bigText As String = FtpCoreTests.MakeText(5000)
         Dim payload As FtpBuffer = FtpEngineContract.BinaryPayload(2048)

         Try
            client.MakeDirectory("/data")
         Catch exNotConnected As Exception
            kindName = FtpErrorInfo.KindNameOf(exNotConnected)
         End Try
         h.Equal(kindName, "NotConnected", "operations require a connection")

         kindName = ""
         Try
            client.Connect()
         Catch exAuth As Exception
            kindName = FtpErrorInfo.KindNameOf(exAuth)
         End Try
         h.Equal(kindName, "AuthenticationFailed", "wrong password")
         h.Check(Not client.IsConnected(), "not connected after auth failure")

         cfg.Security = FtpSecurityMode.ExplicitTls()
         cfg.Password = "secret"
         kindName = ""
         Try
            client.Connect()
         Catch exTls As Exception
            kindName = FtpErrorInfo.KindNameOf(exTls)
         End Try
         h.Equal(kindName, "NotSupported", "TLS refused when the engine lacks it")
         cfg.Security = FtpSecurityMode.Plain()

         client.Connect()
         h.Check(client.IsConnected(), "connected")
         h.Equal(client.CurrentDirectory(), "/", "starts at root")

         h.Equal(CStr(client.MakeDirectory("/data/in")), "2", "make directory creates parents")
         h.Equal(CStr(client.MakeDirectory("/data/in")), "0", "make directory is idempotent")
         h.Check(client.DirectoryExists("/data/in"), "directory exists")

         ' Upload with progress (5 chunks of 1 KB, no throttling).
         localFs.WriteText("M:\work\big.txt", bigText)
         options.ChunkSize = 1024
         options.ProgressIntervalMs = 0
         options.OnProgress = hook.OnProgress
         result = client.Upload("M:\work\big.txt", "/data/in/big.txt", options)
         h.Check(result.IsCompleted(), "upload completed")
         h.Equal(result.BytesTransferred.ToString(), "5000", "upload bytes")
         h.Check(hook.Events >= 3, "progress events delivered")
         h.Equal(CStr(hook.LastPercent), "100", "final progress is 100%")
         h.Check(hook.SawFinal, "final event flagged")
         result.Free()
         h.Equal(client.FileSize("/data/in/big.txt").ToString(), "5000", "remote size")

         result = client.Download("/data/in/big.txt", "M:\back\big.txt", Null)
         h.Check(result.IsCompleted(), "download completed")
         result.Free()
         h.Check(localFs.ReadText("M:\back\big.txt") = bigText, "download content matches")

         ' Binary round trip.
         localFs.WriteBytes("M:\work\bytes.bin", payload)
         result = client.Upload("M:\work\bytes.bin", "/data/bytes.bin", Null)
         result.Free()
         result = client.Download("/data/bytes.bin", "M:\back\bytes.bin", Null)
         result.Free()
         h.Check(localFs.ReadBuffer("M:\back\bytes.bin").SameBytes(payload), "binary round trip")

         ' Adaptive chunk sizing keeps the copy byte exact.
         options.AdaptiveChunk = True
         options.MinChunkSize = 1024
         options.MaxChunkSize = 4096
         options.ChunkTargetMs = 50
         result = client.Upload("M:\work\big.txt", "/adaptive/big.txt", options)
         h.Check(result.IsCompleted(), "adaptive upload completed")
         h.Equal(result.BytesTransferred.ToString(), "5000", "adaptive upload bytes")
         result.Free()
         result = client.Download("/adaptive/big.txt", "M:\back\adaptive.txt", options)
         h.Check(result.IsCompleted(), "adaptive download completed")
         result.Free()
         h.Check(localFs.ReadText("M:\back\adaptive.txt") = bigText, "adaptive round trip matches")
         client.RemoveDirectory("/adaptive", True)
         options.AdaptiveChunk = False

         ' Overwrite policies.
         options.OnProgress = Null
         options.Overwrite = FtpOverwritePolicy.Skip()
         result = client.Upload("M:\work\big.txt", "/data/in/big.txt", options)
         h.Check(result.IsSkipped(), "skip existing remote file")
         result.Free()
         options.Overwrite = FtpOverwritePolicy.Reject()
         kindName = ""
         Try
            result = client.Download("/data/in/big.txt", "M:\back\big.txt", options)
            result.Free()
         Catch exReject As Exception
            kindName = FtpErrorInfo.KindNameOf(exReject)
         End Try
         h.Equal(kindName, "AlreadyExists", "reject existing local file")
         options.Overwrite = FtpOverwritePolicy.Overwrite()

         ' Cancellation from the progress callback.
         hook.Reset()
         hook.Control = cancelControl
         hook.CancelAtEvent = 2
         options.Control = cancelControl
         options.OnProgress = hook.OnProgress
         result = client.Upload("M:\work\big.txt", "/data/in/cancel.txt", options)
         h.Check(result.IsCancelled(), "upload cancelled")
         h.Check(cancelControl.WasCancelled(), "control marked cancelled")
         h.Check(Not client.FileExists("/data/in/cancel.txt"), "partial remote file removed")
         result.Free()
         cancelControl.Reset()
         hook.Reset()
         options.Control = Null
         options.OnProgress = Null

         ' Failure in the middle of a transfer.
         engine.FailPath = "/data/in/fail.txt"
         kindName = ""
         Try
            result = client.Upload("M:\work\big.txt", "/data/in/fail.txt", options)
            result.Free()
         Catch exFail As Exception
            kindName = FtpErrorInfo.KindNameOf(exFail)
         End Try
         h.Equal(kindName, "TransferFailed", "upload failure propagates")
         h.Check(Not client.FileExists("/data/in/fail.txt"), "failed upload leaves no partial file")

         engine.FailPath = "/data/in/big.txt"
         kindName = ""
         Try
            result = client.Download("/data/in/big.txt", "M:\back\fail.txt", options)
            result.Free()
         Catch exFailDown As Exception
            kindName = FtpErrorInfo.KindNameOf(exFailDown)
         End Try
         h.Equal(kindName, "TransferFailed", "download failure propagates")
         h.Check(Not localFs.FileExists("M:\back\fail.txt"), "failed download leaves no partial file")
         engine.FailPath = ""

         ' Files and listing.
         client.Rename("/data/bytes.bin", "/data/in/moved.bin")
         h.Check(client.FileExists("/data/in/moved.bin"), "rename moves the file")
         entries = client.ListDirectory("/data/in", "*.txt")
         h.Equal(CStr(entries.Count()), "1", "list with pattern")
         entries.Free()
         Dim treeOptions As New FtpListOptions("*", True)
         entries = client.Search("/data", treeOptions)
         treeOptions.Free()
         h.Equal(CStr(entries.Count()), "3", "recursive search (1 dir + 2 files)")
         entries.Free()
         client.ChangeDirectory("/data/in")
         h.Check(client.FileExists("moved.bin"), "relative path after change directory")
         client.DeleteFile("moved.bin")
         h.Check(Not client.FileExists("/data/in/moved.bin"), "delete file")
         client.ChangeDirectory("/")

         kindName = ""
         Try
            client.RemoveDirectory("/data", False)
         Catch exNotEmpty As Exception
            kindName = FtpErrorInfo.KindNameOf(exNotEmpty)
         End Try
         h.Equal(kindName, "PermissionDenied", "non-recursive remove refuses a non-empty directory")
         client.RemoveDirectory("/data", True)
         h.Check(Not client.DirectoryExists("/data"), "recursive remove")

         client.Disconnect()
         h.Check(Not client.IsConnected(), "disconnected")

         payload.Free()
         options.Free()
         cancelControl.Free()
         hook.Free()
      End Sub

      ' ResumePartial, automatic retries and pause/continue (streaming fake engine).
      Shared Sub TestResume(h As FtpTestHarness)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(True)
         engine.AttachLocal(localFs)
         Dim cfg As New FtpConnectionConfig("fake.local", "user", "")
         Dim client As New FtpClient(cfg, engine, localFs)
         h.Section("Resume, retry and pause")
         Try
            FtpCoreTests.ResumeScenario(h, client, engine, localFs)
         Catch ex As Exception
            h.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         client.Free()
      End Sub

      Shared Sub ResumeScenario(h As FtpTestHarness, client As FtpClient, engine As FtpFakeEngine, localFs As FtpMemoryLocalFileSystem)
         Dim kindName As String = ""
         Dim result As FtpTransferResult
         Dim bigText As String = FtpCoreTests.MakeText(5000)
         Dim options As New FtpTransferOptions()
         Dim hook As New FtpProgressHook()
         Dim pauseControl As New FtpTransferControl()
         Dim connectsBefore As Integer = 0
         Dim seamOpts As FtpVerifyOptions = Null
         Dim verdict As FtpVerifyResult = Null
         options.ChunkSize = 1024
         options.ProgressIntervalMs = 0
         client.Connect()
         h.Check(client.Capabilities().HasResume(), "streaming engine advertises resume")
         localFs.WriteText("M:\work\big.txt", bigText)
         localFs.WriteText("M:\work\head.txt", Left(bigText, 2048))

         ' Upload continues a smaller remote file.
         result = client.Upload("M:\work\head.txt", "/r/big.txt", Null)
         result.Free()
         options.ResumePartial = True
         result = client.Upload("M:\work\big.txt", "/r/big.txt", options)
         h.Check(result.IsCompleted(), "resumed upload completed")
         h.Equal(result.ResumedFrom.ToString(), "2048", "upload resumed from the remote size")
         h.Equal(result.BytesTransferred.ToString(), "5000", "resumed upload bytes include the partial")
         h.Equal(CStr(result.SeamCount()), "1", "resumed upload records one seam")
         h.Equal(result.SeamAt(0).ToString(), "2048", "seam at the resume offset")
         result.Free()
         result = client.Download("/r/big.txt", "M:\back\r.txt", Null)
         result.Free()
         h.Check(localFs.ReadText("M:\back\r.txt") = bigText, "resumed upload content matches")

         ' A destination with the full size is considered done.
         result = client.Upload("M:\work\big.txt", "/r/big.txt", options)
         h.Check(result.IsCompleted(), "complete destination reported as completed")
         h.Equal(CStr(result.Attempts), "0", "complete destination needs no transfer")
         h.Equal(CStr(result.SeamCount()), "0", "complete destination has no seam")
         result.Free()

         ' Download continues a smaller local file.
         localFs.WriteText("M:\back\partial.txt", Left(bigText, 3000))
         result = client.Download("/r/big.txt", "M:\back\partial.txt", options)
         h.Check(result.IsCompleted(), "resumed download completed")
         h.Equal(result.ResumedFrom.ToString(), "3000", "download resumed from the local size")
         result.Free()
         h.Check(localFs.ReadText("M:\back\partial.txt") = bigText, "resumed download content matches")

         ' A larger destination is not a partial copy: it follows Overwrite.
         localFs.WriteText("M:\back\larger.txt", bigText & "extra")
         result = client.Download("/r/big.txt", "M:\back\larger.txt", options)
         h.Equal(result.ResumedFrom.ToString(), "0", "larger destination restarts")
         h.Equal(CStr(result.SeamCount()), "0", "restarted destination has no seam")
         result.Free()
         h.Check(localFs.ReadText("M:\back\larger.txt") = bigText, "larger destination overwritten")

         ' Transient upload failure: retry reconnects and continues from the remote size.
         options.MaxRetries = 2
         options.RetryDelayMs = 0
         engine.FailPath = "/r/retry.txt"
         engine.FailOnce = True
         connectsBefore = engine.ConnectCount
         result = client.Upload("M:\work\big.txt", "/r/retry.txt", options)
         h.Check(result.IsCompleted(), "upload completed after a retry")
         h.Equal(CStr(result.Attempts), "2", "second attempt finished the upload")
         h.Equal(CStr(result.SeamCount()), "1", "retry records its seam")
         h.Check((result.SeamAt(0) > 0) And (result.SeamAt(0) < result.TotalBytes), "retry seam inside the file")
         h.Equal(result.ResumedFrom.ToString(), "0", "ResumedFrom stays the initial offset")
         result.Free()
         h.Check(engine.ConnectCount > connectsBefore, "retry reconnected")
         result = client.Download("/r/retry.txt", "M:\back\retry-up.txt", Null)
         result.Free()
         h.Check(localFs.ReadText("M:\back\retry-up.txt") = bigText, "retried upload content matches")

         ' Transient download failure: retry continues from the local size.
         engine.FailPath = "/r/big.txt"
         engine.FailOnce = True
         result = client.Download("/r/big.txt", "M:\back\retry-down.txt", options)
         h.Check(result.IsCompleted(), "download completed after a retry")
         h.Equal(CStr(result.Attempts), "2", "second attempt finished the download")
         result.Free()
         h.Check(localFs.ReadText("M:\back\retry-down.txt") = bigText, "retried download content matches")

         ' Initial resume plus a retry: both seams are kept and become verify windows.
         result = client.Upload("M:\work\head.txt", "/r/seams.txt", Null)
         result.Free()
         engine.FailPath = "/r/seams.txt"
         engine.FailOnce = True
         result = client.Upload("M:\work\big.txt", "/r/seams.txt", options)
         h.Check(result.IsCompleted(), "resume with retry completed")
         h.Equal(CStr(result.SeamCount()), "2", "resume and retry seams recorded")
         h.Equal(result.SeamAt(0).ToString(), "2048", "first seam is the initial resume")
         h.Check(result.SeamAt(1) > result.SeamAt(0), "second seam is the retry offset")
         seamOpts = New FtpVerifyOptions()
         seamOpts.SampleSize = 64
         seamOpts.SampleCount = 2
         seamOpts.AddSeamsOf(result)
         h.Equal(CStr(seamOpts.OffsetCount()), "2", "AddSeamsOf adds one window per seam")
         seamOpts.AddSeamsOf(Null)
         h.Equal(CStr(seamOpts.OffsetCount()), "2", "AddSeamsOf ignores Null")
         result.Free()
         verdict = client.Verify("M:\work\big.txt", "/r/seams.txt", seamOpts)
         h.Check(verdict.Matches, "seam windows match after resume and retry")
         h.Equal(CStr(verdict.SamplesChecked), "4", "head, tail and two seam windows")
         verdict.Free()
         seamOpts.Free()

         ' Retries exhausted: the error propagates and the partial file stays for a later resume.
         options.MaxRetries = 1
         engine.FailPath = "/r/keep.txt"
         engine.FailOnce = False
         kindName = ""
         Try
            result = client.Upload("M:\work\big.txt", "/r/keep.txt", options)
            result.Free()
         Catch exKeep As Exception
            kindName = FtpErrorInfo.KindNameOf(exKeep)
         End Try
         h.Equal(kindName, "TransferFailed", "failure after the last retry propagates")
         h.Check(client.FileExists("/r/keep.txt"), "partial kept when ResumePartial is on")
         engine.FailPath = ""
         result = client.Upload("M:\work\big.txt", "/r/keep.txt", options)
         h.Check(result.ResumedFrom > 0, "later call resumes the kept partial")
         h.Check(result.IsCompleted(), "kept partial completed")
         result.Free()
         h.Equal(client.FileSize("/r/keep.txt").ToString(), "5000", "kept partial final size")

         ' Network stays down across retries: surfaces ConnectionFailed (not NotConnected) and preserves partial.
         engine.FailPath = "/r/offline.txt"
         engine.FailOnce = True
         engine.Offline = True
         kindName = ""
         Try
            result = client.Upload("M:\work\big.txt", "/r/offline.txt", options)
            result.Free()
         Catch exOffline As Exception
            kindName = FtpErrorInfo.KindNameOf(exOffline)
         End Try
         h.Equal(kindName, "ConnectionFailed", "offline reconnect surfaces ConnectionFailed")
         engine.Offline = False
         engine.FailPath = ""
         client.Connect()
         h.Check(client.FileExists("/r/offline.txt"), "partial kept after offline retries")
         result = client.Upload("M:\work\big.txt", "/r/offline.txt", options)
         h.Check(result.ResumedFrom > 0, "offline partial resumed after reconnect")
         result.Free()
         h.Equal(client.FileSize("/r/offline.txt").ToString(), "5000", "offline partial final size")

         ' Pause and continue from the progress callback.
         options.ResumePartial = False
         options.MaxRetries = 0
         hook.Control = pauseControl
         hook.PauseAtEvent = 2
         hook.ContinueAfterPausedEvents = 3
         options.Control = pauseControl
         options.OnProgress = hook.OnProgress
         result = client.Upload("M:\work\big.txt", "/r/paused.txt", options)
         h.Check(result.IsCompleted(), "paused upload completed after continue")
         h.Check(hook.PausedEvents >= 3, "progress keeps flowing while paused")
         h.Check(Not pauseControl.PauseRequested(), "pause released")
         result.Free()
         h.Equal(client.FileSize("/r/paused.txt").ToString(), "5000", "paused upload size")

         ' Cancel while paused.
         hook.Reset()
         pauseControl.Reset()
         hook.PauseAtEvent = 2
         hook.CancelAtEvent = 5
         result = client.Upload("M:\work\big.txt", "/r/paused-cancel.txt", options)
         h.Check(result.IsCancelled(), "cancel ends a pause")
         result.Free()
         h.Check(Not client.FileExists("/r/paused-cancel.txt"), "cancelled paused upload removed")
         options.Control = Null
         options.OnProgress = Null

         ' Server without REST: resume falls back to a full transfer.
         engine.RefuseRestart = True
         options.ResumePartial = True
         result = client.Upload("M:\work\head.txt", "/r/norest.txt", Null)
         result.Free()
         result = client.Upload("M:\work\big.txt", "/r/norest.txt", options)
         h.Check(result.IsCompleted(), "upload completes when REST is refused")
         h.Equal(result.ResumedFrom.ToString(), "0", "refused REST restarts the upload")
         h.Equal(CStr(result.SeamCount()), "0", "refused REST leaves no seam")
         result.Free()
         h.Equal(client.FileSize("/r/norest.txt").ToString(), "5000", "refused REST upload size")
         localFs.WriteText("M:\back\norest.txt", Left(bigText, 1000))
         result = client.Download("/r/norest.txt", "M:\back\norest.txt", options)
         h.Check(result.IsCompleted(), "download completes when REST is refused")
         result.Free()
         h.Check(localFs.ReadText("M:\back\norest.txt") = bigText, "refused REST download content matches")
         engine.RefuseRestart = False

         client.RemoveDirectory("/r", True)
         client.Disconnect()
         options.Free()
         pauseControl.Free()
         hook.Free()
      End Sub

      ' Folder upload/download with plans, reports and ContinueOnError.
      Shared Sub TestFolders(h As FtpTestHarness, pStreaming As Boolean)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(pStreaming)
         engine.AttachLocal(localFs)
         Dim client As New FtpClient(New FtpConnectionConfig("fake.local", "user", "pw"), engine, localFs)
         h.Section("Folders " & client.EngineName())
         Try
            FtpCoreTests.FolderScenario(h, client, engine, localFs)
         Catch ex As Exception
            h.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         client.Free()
      End Sub

      Shared Sub FolderScenario(h As FtpTestHarness, client As FtpClient, engine As FtpFakeEngine, localFs As FtpMemoryLocalFileSystem)
         Dim report As FtpTransferReport
         Dim hook As New FtpProgressHook()
         Dim options As New FtpTransferOptions()
         options.ProgressIntervalMs = 0
         options.OnProgress = hook.OnProgress

         localFs.WriteText("M:\tree\a.txt", "alpha")
         localFs.WriteText("M:\tree\sub\b.txt", "bravo")
         localFs.WriteText("M:\tree\sub\deep\c.log", "charlie")
         localFs.EnsureDirectory("M:\tree\empty")
         client.Connect()

         report = client.UploadFolder("M:\tree", "/backup", options)
         h.Check(report.IsSuccess(), "folder upload succeeded")
         h.Equal(CStr(report.CompletedCount()), "3", "folder upload files")
         h.Equal(report.TotalBytes().ToString(), "17", "folder upload bytes")
         h.Check(report.DirectoriesCreated >= 4, "folder upload created directories")
         report.Free()
         h.Check(client.FileExists("/backup/sub/deep/c.log"), "nested file uploaded")
         h.Check(client.DirectoryExists("/backup/empty"), "empty directory uploaded")
         h.Equal(CStr(hook.MaxFileIndex), "3", "batch progress reports file index")
         h.Equal(CStr(hook.LastOverallPercent), "100", "batch progress reaches 100%")

         report = client.UploadFolder("M:\tree", "/only_txt", Null, "*.txt", True)
         h.Equal(CStr(report.CompletedCount()), "2", "folder upload with pattern")
         report.Free()

         report = client.UploadFolder("M:\tree", "/flat", Null, "*", False)
         h.Equal(CStr(report.CompletedCount()), "1", "non-recursive folder upload")
         report.Free()

         report = client.DownloadFolder("/backup", "M:\restore", Null)
         h.Equal(CStr(report.CompletedCount()), "3", "folder download files")
         report.Free()
         h.Equal(localFs.ReadText("M:\restore\sub\deep\c.log"), "charlie", "folder download content")
         h.Check(localFs.DirectoryExists("M:\restore\empty"), "empty directory downloaded")

         options.OnProgress = Null
         options.Overwrite = FtpOverwritePolicy.Skip()
         report = client.DownloadFolder("/backup", "M:\restore", options)
         h.Equal(CStr(report.SkippedCount()), "3", "folder download skips existing files")
         report.Free()
         options.Overwrite = FtpOverwritePolicy.Overwrite()

         engine.FailPath = "/backup/a.txt"
         options.ContinueOnError = True
         report = client.DownloadFolder("/backup", "M:\retry", options)
         h.Equal(CStr(report.FailedCount()), "1", "ContinueOnError records the failure")
         h.Equal(CStr(report.CompletedCount()), "2", "ContinueOnError keeps going")
         h.Check(Not report.IsSuccess(), "report not successful")
         If report.Count() > 0 Then
            h.Check(report.ResultAt(0).ErrorKind.IsValue(FtpErrorKind.TransferFailed()), "failure kind recorded")
         End If
         report.Free()
         options.ContinueOnError = False
         report = client.DownloadFolder("/backup", "M:\stop", options)
         h.Equal(CStr(report.Count()), "1", "stop at first failure")
         report.Free()
         engine.FailPath = ""

         Dim kindName As String = ""
         Try
            report = client.UploadFolder("M:\missing", "/x", Null)
            report.Free()
         Catch exMissing As Exception
            kindName = FtpErrorInfo.KindNameOf(exMissing)
         End Try
         h.Equal(kindName, "LocalIoFailed", "missing local folder")

         client.Disconnect()
         options.Free()
         hook.Free()
      End Sub

      Shared Sub TestContract(h As FtpTestHarness, pStreaming As Boolean)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(pStreaming)
         engine.AttachLocal(localFs)
         Dim cfg As New FtpConnectionConfig("fake.local", "user", "pw")
         FtpEngineContract.Run(engine, cfg, localFs, "M:\contract", "/contract", h)
         cfg.Free()
         engine.Free()
         localFs.Free()
      End Sub

      Shared Function MakeText(pLength As Integer) As String
         Dim alphabet As String = "abcdefghijklmnopqrstuvwxyz0123456789"
         Dim result As String = ""
         Dim i As Integer
         For i = 1 To pLength
            result = result & Mid(alphabet, (i Mod 36) + 1, 1)
         Next
         MakeText = result
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
