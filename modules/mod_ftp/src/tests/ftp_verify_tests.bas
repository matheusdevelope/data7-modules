Imports mod_tobject
Imports ftp_error_info
Imports ftp_int64
Imports ftp_buffer
Imports ftp_connection_config
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_transfer_result
Imports ftp_client
Imports ftp_test_harness
Imports ftp_memory_local_file_system
Imports ftp_fake_engine
Imports ftp_engine_contract

Namespace ftp_verify_tests

   ' Sampling verification (FtpClient.Verify) against the fake engine: no network, no disk.
   Class FtpVerifyTests
      Inherits TTObject

      Shared Sub Run(h As FtpTestHarness)
         FtpVerifyTests.TestStreaming(h)
         FtpVerifyTests.TestWholeFile(h)
      End Sub

      Shared Sub TestStreaming(h As FtpTestHarness)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(True)
         engine.AttachLocal(localFs)
         Dim client As New FtpClient(New FtpConnectionConfig("fake.local", "user", ""), engine, localFs)
         h.Section("Verify FakeEngine(streaming)")
         Try
            FtpVerifyTests.StreamingScenario(h, client, engine, localFs)
         Catch ex As Exception
            h.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         client.Free()
      End Sub

      Shared Sub StreamingScenario(h As FtpTestHarness, client As FtpClient, engine As FtpFakeEngine, localFs As FtpMemoryLocalFileSystem)
         Dim kindName As String = ""
         Dim uploaded As FtpTransferResult
         Dim verdict As FtpVerifyResult
         Dim options As New FtpVerifyOptions()
         Dim copyOptions As FtpVerifyOptions
         Dim payload As FtpBuffer = FtpEngineContract.BinaryPayload(20000)
         Dim small As FtpBuffer = FtpEngineContract.BinaryPayload(3000)
         Dim shortData As FtpBuffer = FtpEngineContract.BinaryPayload(1000)
         Dim stored As FtpBuffer = Null
         localFs.WriteBytes("M:\v\a.bin", payload)
         localFs.WriteBytes("M:\v\small.bin", small)
         localFs.WriteBytes("M:\v\short.bin", shortData)
         client.Connect()
         uploaded = client.Upload("M:\v\a.bin", "/v/a.bin", Null)
         uploaded.Free()
         uploaded = client.Upload("M:\v\small.bin", "/v/small.bin", Null)
         uploaded.Free()
         uploaded = client.Upload("M:\v\short.bin", "/v/short.bin", Null)
         uploaded.Free()
         stored = engine.MemoryStore().FindFile("/v/a.bin").Data

         ' Sparse samples: head, two spaced windows and tail (4 x 512 bytes of 20000).
         options.SampleSize = 512
         options.SampleCount = 4
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(verdict.Matches, "identical file matches")
         h.Equal(CStr(verdict.SamplesChecked), "4", "four windows compared")
         h.Equal(verdict.BytesCompared.ToString(), "2048", "bytes compared")
         h.Check(Not verdict.CoversWholeFile, "sparse samples do not cover the file")
         h.Check(Not verdict.LimitedByEngine, "engine can seek")
         h.Equal(verdict.MismatchOffset.ToString(), "-1", "no mismatch offset")
         verdict.Free()

         ' Defaults (64 KB windows) cover a 20000-byte file entirely.
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", Null)
         h.Check(verdict.Matches And verdict.CoversWholeFile, "default options cover a small file")
         h.Equal(verdict.BytesCompared.ToString(), "20000", "whole file compared")
         verdict.Free()

         ' Small file: consecutive windows cover every byte.
         copyOptions = New FtpVerifyOptions()
         copyOptions.SampleSize = 1024
         copyOptions.SampleCount = 4
         verdict = client.Verify("M:\v\small.bin", "/v/small.bin", copyOptions)
         h.Check(verdict.Matches And verdict.CoversWholeFile, "small file fully covered")
         h.Equal(CStr(verdict.SamplesChecked), "3", "three consecutive windows")
         h.Equal(verdict.BytesCompared.ToString(), "3000", "small file bytes compared")
         verdict.Free()
         engine.MemoryStore().FindFile("/v/small.bin").Data.WriteByte(2999, 255)
         verdict = client.Verify("M:\v\small.bin", "/v/small.bin", copyOptions)
         h.Check(Not verdict.Matches, "last byte difference detected")
         h.Equal(verdict.MismatchOffset.ToString(), "2999", "last byte offset")
         verdict.Free()
         copyOptions.Free()

         ' Corrupted head and tail are always sampled.
         stored.WriteByte(100, 255)
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(Not verdict.Matches, "head corruption detected")
         h.Equal(verdict.MismatchOffset.ToString(), "100", "head mismatch offset")
         h.Check(Len(verdict.Reason) > 0, "mismatch explains itself")
         verdict.Free()
         stored.WriteByte(100, 100)
         stored.WriteByte(19990, 255)
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(Not verdict.Matches, "tail corruption detected")
         h.Equal(verdict.MismatchOffset.ToString(), "19990", "tail mismatch offset")
         verdict.Free()
         stored.WriteByte(19990, 22)

         ' A difference between windows is missed unless an offset of interest points at it.
         stored.WriteByte(3000, 255)
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(verdict.Matches, "unsampled corruption is not seen by the default plan")
         h.Check(Not verdict.CoversWholeFile, "and the result says it is only a sample")
         verdict.Free()
         options.AddOffset(FtpInt64.FromLong(3000))
         copyOptions = options.Clone()
         h.Equal(CStr(copyOptions.OffsetCount()), "1", "clone keeps the offsets")
         copyOptions.Free()
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(Not verdict.Matches, "extra offset reaches the corruption")
         h.Equal(verdict.MismatchOffset.ToString(), "3000", "extra offset mismatch")
         h.Equal(CStr(verdict.SamplesChecked), "4", "windows before the mismatch")
         verdict.Free()
         stored.WriteByte(3000, 184)

         ' Different sizes are reported without reading any window.
         verdict = client.Verify("M:\v\a.bin", "/v/short.bin", options)
         h.Check(Not verdict.Matches, "size difference detected")
         h.Equal(Left(verdict.Reason, 12), "Size differs", "size difference reason")
         h.Equal(CStr(verdict.SamplesChecked), "0", "no window read on a size difference")
         verdict.Free()

         ' Server without REST: only the first window can be compared.
         stored.WriteByte(6500, 255)
         engine.RefuseRestart = True
         verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
         h.Check(verdict.Matches, "head still matches without REST")
         h.Check(verdict.LimitedByEngine, "result flags the limited check")
         h.Check(Not verdict.CoversWholeFile, "limited check is not a whole-file check")
         h.Equal(CStr(verdict.SamplesChecked), "1", "only the head compared")
         verdict.Free()
         engine.RefuseRestart = False
         stored.WriteByte(6500, 100)

         kindName = ""
         Try
            verdict = client.Verify("M:\v\a.bin", "/v/missing.bin", options)
            verdict.Free()
         Catch exMissing As Exception
            kindName = FtpErrorInfo.KindNameOf(exMissing)
         End Try
         h.Equal(kindName, "NotFound", "missing remote file")

         kindName = ""
         Try
            verdict = client.Verify("M:\v\missing.bin", "/v/a.bin", options)
            verdict.Free()
         Catch exLocal As Exception
            kindName = FtpErrorInfo.KindNameOf(exLocal)
         End Try
         h.Equal(kindName, "LocalIoFailed", "missing local file")

         kindName = ""
         options.SampleSize = 0
         Try
            verdict = client.Verify("M:\v\a.bin", "/v/a.bin", options)
            verdict.Free()
         Catch exOptions As Exception
            kindName = FtpErrorInfo.KindNameOf(exOptions)
         End Try
         h.Equal(kindName, "InvalidArgument", "invalid sample size")

         client.Disconnect()
         options.Free()
         payload.Free()
         small.Free()
         shortData.Free()
      End Sub

      ' Engines without streaming cannot read ranges: Verify says so instead of guessing.
      Shared Sub TestWholeFile(h As FtpTestHarness)
         Dim localFs As New FtpMemoryLocalFileSystem()
         Dim engine As New FtpFakeEngine(False)
         engine.AttachLocal(localFs)
         Dim client As New FtpClient(New FtpConnectionConfig("fake.local", "user", ""), engine, localFs)
         h.Section("Verify FakeEngine(whole-file)")
         Dim kindName As String = ""
         Dim uploaded As FtpTransferResult
         Dim verdict As FtpVerifyResult
         Dim sameSize As FtpBuffer = FtpEngineContract.BinaryPayload(2000)
         Dim differentSize As FtpBuffer = FtpEngineContract.BinaryPayload(1500)
         localFs.WriteBytes("M:\w\a.bin", sameSize)
         localFs.WriteBytes("M:\w\b.bin", differentSize)
         Try
            client.Connect()
            uploaded = client.Upload("M:\w\a.bin", "/w/a.bin", Null)
            uploaded.Free()
            verdict = client.Verify("M:\w\b.bin", "/w/a.bin", Null)
            h.Check(Not verdict.Matches, "size difference is still reported")
            verdict.Free()
            Try
               verdict = client.Verify("M:\w\a.bin", "/w/a.bin", Null)
               verdict.Free()
            Catch exWhole As Exception
               kindName = FtpErrorInfo.KindNameOf(exWhole)
            End Try
            h.Equal(kindName, "NotSupported", "range comparison needs a streaming engine")
         Catch ex As Exception
            h.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         sameSize.Free()
         differentSize.Free()
         client.Free()
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
