Imports Collections
Imports TFile
Imports mod_tobject
Imports ftp_error_info
Imports ftp_int64
Imports ftp_path
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_progress
Imports ftp_transfer_result
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_win32_local_file_system
Imports ftp_client
Imports ftp_test_harness
Imports ftp_wininet_engine
Imports ftp_wininet_live_tests

Namespace ftp_wininet_large_file_test

   ' Prints one progress line per interval: percent, bytes, rate, ETA and elapsed time.
   Class FtpLargeProgressPrinter
      Inherits TTObject

      Events As Integer

      Sub New()
         MyBase.New()
         me.Events = 0
      End Sub

      Sub OnProgress(pProgress As FtpTransferProgress)
         me.Events = me.Events + 1
         Dim eta As String = "--:--:--"
         If pProgress.EtaSeconds >= 0 Then
            eta = FtpLargeProgressPrinter.Clock(pProgress.EtaSeconds)
         End If
         Dim line As String = "[" & Right("  " & CStr(pProgress.Percent), 3) & "%] "
         line = line & FtpLargeProgressPrinter.Size(pProgress.Transferred) & " / " & FtpLargeProgressPrinter.Size(pProgress.Total)
         line = line & " | " & FtpLargeProgressPrinter.Size(pProgress.BytesPerSecond) & "/s"
         line = line & " | chunk " & FtpLargeProgressPrinter.Size(FtpInt64.FromLong(pProgress.ChunkSize))
         line = line & " | ETA " & eta
         line = line & " | elapsed " & FtpLargeProgressPrinter.Clock(CInt(Int(pProgress.ElapsedMs / 1000)))
         If pProgress.Attempt > 1 Then
            line = line & " | attempt " & CStr(pProgress.Attempt)
         End If
         If pProgress.IsPaused Then
            line = line & " | paused"
         End If
         If pProgress.IsFinal Then
            line = line & " | final"
         End If
         print(line)
         Forms.ProcessMessages()
      End Sub

      ' Human readable size: "1.25 GB", "850.3 MB", "12 KB".
      Shared Function Size(pBytes As Int64) As String
         Dim amount As Double = FtpInt64.ToDouble(pBytes)
         Dim unitName As String = "B"
         If amount >= 1073741824 Then
            amount = amount / 1073741824
            unitName = "GB"
         ElseIf amount >= 1048576 Then
            amount = amount / 1048576
            unitName = "MB"
         ElseIf amount >= 1024 Then
            amount = amount / 1024
            unitName = "KB"
         End If
         Dim tenths As Double = Int(amount * 100) / 100
         Size = CStr(tenths) & " " & unitName
      End Function

      ' Seconds as hh:nn:ss.
      Shared Function Clock(pSeconds As Long) As String
         Dim total As Long = pSeconds
         If total < 0 Then
            total = 0
         End If
         Dim hoursPart As Long = CInt(Int(total / 3600))
         Dim minutesPart As Long = CInt(Int((total - hoursPart * 3600) / 60))
         Dim secondsPart As Long = total - hoursPart * 3600 - minutesPart * 60
         Clock = Right("0" & CStr(hoursPart), 2) & ":" & Right("0" & CStr(minutesPart), 2) & ":" & Right("0" & CStr(secondsPart), 2)
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Opt-in manual test: uploads one big local file to <RemoteRoot>/large and prints the progress.
   ' Enabled only when ftp_live.settings has LargeFile=<local path>. Optional keys:
   '   LargeChunkKB=1024        starting chunk size in KB
   '   LargeAdaptive=true       adaptive chunk sizing (LargeMinChunkKB..LargeMaxChunkKB, LargeTargetMs)
   '   LargeMinChunkKB=64, LargeMaxChunkKB=16384, LargeTargetMs=250
   '   LargeIntervalMs=2000     minimum interval between printed progress lines
   '   LargeKeepRemote=true     keeps the uploaded file on the server (false deletes it afterwards)
   '   LargeResume=true         resumes a smaller partial file already on the server
   '   LargeMaxRetries=3, LargeRetryDelayMs=5000
   '   LargeVerify=true         after the upload, reads LargeVerifySamples windows of LargeVerifySampleKB back and compares them
   '   LargeVerifySampleKB=1024, LargeVerifySamples=16   (the resume seam is added as an extra window)
   ' A failed upload never deletes the remote file automatically, so it can be resumed or inspected.
   Class FtpWinInetLargeFileTest
      Inherits TTObject

      Shared Function RunAll(pSettingsPath As String) As Boolean
         Dim settingsFile As String = FtpWinInetLiveTests.LocateSettings(pSettingsPath)
         If settingsFile = "" Then
            RunAll = True
            Exit Function
         End If

         Dim pairs As New StringList()
         pairs.Text = TFile.ReadAllText(settingsFile)
         Dim enabledText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "Enabled", "true")))
         Dim host As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "Host", ""))
         Dim portText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "Port", "21"))
         Dim userName As String = FtpWinInetLiveTests.ReadSetting(pairs, "UserName", "")
         Dim password As String = FtpWinInetLiveTests.ReadSetting(pairs, "Password", "")
         Dim passiveText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "Passive", "true")))
         Dim remoteRoot As String = FtpPath.Normalize(FtpWinInetLiveTests.ReadSetting(pairs, "RemoteRoot", "/mod_ftp_live"))
         Dim largeFile As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeFile", ""))
         Dim chunkText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeChunkKB", "1024"))
         Dim intervalText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeIntervalMs", "2000"))
         Dim keepText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeKeepRemote", "true")))
         Dim adaptiveText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeAdaptive", "true")))
         Dim minKbText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeMinChunkKB", "64"))
         Dim maxKbText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeMaxChunkKB", "16384"))
         Dim targetText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeTargetMs", "250"))
         Dim resumeText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeResume", "true")))
         Dim retriesText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeMaxRetries", "3"))
         Dim retryDelayText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeRetryDelayMs", "5000"))
         Dim verifyText As String = LCase(Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeVerify", "true")))
         Dim verifyKbText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeVerifySampleKB", "1024"))
         Dim verifyCountText As String = Trim(FtpWinInetLiveTests.ReadSetting(pairs, "LargeVerifySamples", "16"))
         pairs.Free()

         If (largeFile = "") Or (enabledText = "false") Or (enabledText = "0") Or (host = "") Then
            RunAll = True
            Exit Function
         End If

         Dim h As New FtpTestHarness()
         h.Section("WinINet Large File Upload")
         If Not TFile.Exists(largeFile) Then
            h.Fail("large file not found", largeFile)
            print("FtpWinInetLargeFileTest: " & h.Summary())
            RunAll = False
            h.Free()
            Exit Function
         End If

         Dim portNum As Integer = CInt(FtpInt64.Parse(portText).ToString())
         If portNum <= 0 Then
            portNum = 21
         End If
         Dim chunkKb As Integer = CInt(FtpInt64.Parse(chunkText).ToString())
         If (chunkKb < 1) Or (chunkKb > 16384) Then
            chunkKb = 1024
         End If
         Dim intervalMs As Integer = CInt(FtpInt64.Parse(intervalText).ToString())
         If intervalMs < 0 Then
            intervalMs = 2000
         End If

         Dim cfg As New FtpConnectionConfig(host, userName, password, portNum)
         cfg.Passive = (passiveText <> "false") And (passiveText <> "0")
         Dim client As New FtpClient(cfg, New FtpWinInetEngine())
         Dim localFs As New FtpWin32LocalFileSystem()
         Dim printer As New FtpLargeProgressPrinter()
         Dim opts As New FtpTransferOptions()
         opts.ChunkSize = chunkKb * 1024
         opts.ProgressIntervalMs = intervalMs
         opts.OnProgress = printer.OnProgress
         opts.DeletePartialOnFailure = False
         opts.AdaptiveChunk = (adaptiveText <> "false") And (adaptiveText <> "0")
         opts.MinChunkSize = CInt(FtpInt64.Parse(minKbText).ToString()) * 1024
         opts.MaxChunkSize = CInt(FtpInt64.Parse(maxKbText).ToString()) * 1024
         opts.ChunkTargetMs = CInt(FtpInt64.Parse(targetText).ToString())
         opts.ResumePartial = (resumeText <> "false") And (resumeText <> "0")
         opts.MaxRetries = CInt(FtpInt64.Parse(retriesText).ToString())
         opts.RetryDelayMs = CInt(FtpInt64.Parse(retryDelayText).ToString())

         Dim remoteDir As String = FtpPath.Combine(remoteRoot, "large")
         Dim remoteFile As String = FtpPath.Combine(remoteDir, FtpPath.NameOf(largeFile))
         Dim localSize As Int64 = localFs.FileSize(largeFile)
         Dim result As FtpTransferResult = Null
         Dim remoteSize As String = ""
         Dim verifyOpts As New FtpVerifyOptions()
         Dim verdict As FtpVerifyResult = Null
         verifyOpts.SampleSize = CInt(FtpInt64.Parse(verifyKbText).ToString()) * 1024
         verifyOpts.SampleCount = CInt(FtpInt64.Parse(verifyCountText).ToString())

         print("Local file : " & largeFile & " (" & FtpLargeProgressPrinter.Size(localSize) & ", " & localSize.ToString() & " bytes)")
         print("Remote file: " & remoteFile)
         If opts.AdaptiveChunk Then
            print("Adaptive chunk: start " & CStr(chunkKb) & " KB, range " & minKbText & ".." & maxKbText & " KB, target " & targetText & " ms per chunk; progress every " & CStr(intervalMs) & " ms")
         Else
            print("Fixed chunk " & CStr(chunkKb) & " KB, progress every " & CStr(intervalMs) & " ms")
         End If
         print("Resume partial: " & CStr(opts.ResumePartial) & ", max retries " & CStr(opts.MaxRetries) & " (delay " & CStr(opts.RetryDelayMs) & " ms)")

         Try
            client.Connect()
            result = client.Upload(largeFile, remoteFile, opts)
            h.Check(result.IsCompleted(), "large upload completed")
            h.Equal(result.BytesTransferred.ToString(), localSize.ToString(), "large upload bytes sent")
            If result.IsFailed() Then
               print("Upload failed: " & result.ErrorMessage)
            End If
            If result.ResumedFrom > 0 Then
               print("Resumed from " & FtpLargeProgressPrinter.Size(result.ResumedFrom) & " already on the server")
            End If
            print("Result: " & result.ToString())
            If result.ElapsedMs > 0 Then
               print("Average rate: " & FtpLargeProgressPrinter.Size(FtpInt64.BytesPerSecond(result.BytesTransferred, result.ElapsedMs)) & "/s in " & FtpLargeProgressPrinter.Clock(CInt(Int(result.ElapsedMs / 1000))))
            End If
            h.Check(printer.Events >= 2, "progress events received")

            remoteSize = client.FileSize(remoteFile).ToString()
            h.Equal(remoteSize, localSize.ToString(), "remote size equals local size")

            ' Integrity check without downloading: head, tail, spaced windows and every resume/retry seam are read back and compared.
            If (verifyText <> "false") And (verifyText <> "0") Then
               verifyOpts.AddSeamsOf(result)
               print("Verifying: " & CStr(verifyOpts.SampleCount) & " windows + " & CStr(verifyOpts.OffsetCount()) & " seam window(s) of " & FtpLargeProgressPrinter.Size(FtpInt64.FromLong(verifyOpts.SampleSize)) & " read back from the server")
               verdict = client.Verify(largeFile, remoteFile, verifyOpts)
               print("Verify: " & verdict.ToString())
               h.Check(verdict.Matches, "remote content matches the local file in the sampled windows")
            End If

            If result.IsCompleted() And (remoteSize = localSize.ToString()) And ((keepText = "false") Or (keepText = "0")) Then
               client.DeleteFile(remoteFile)
               h.Check(Not client.FileExists(remoteFile), "remote large file cleaned up")
               FtpWinInetLargeFileTest.RemoveEmptyDirectoryQuietly(client, remoteDir)
            Else
               print("Remote file kept on server: " & remoteFile)
            End If
            client.Disconnect()
         Catch ex As Exception
            h.Fail("large upload unexpected exception", FtpErrorInfo.MessageOf(ex))
            print("Remote file (possibly partial) kept: " & remoteFile)
         End Try

         If Assigned(result) Then
            result.Free()
         End If
         If Assigned(verdict) Then
            verdict.Free()
         End If
         verifyOpts.Free()
         opts.Free()
         printer.Free()
         localFs.Free()
         client.Free()

         print("FtpWinInetLargeFileTest: " & h.Summary())
         RunAll = h.Success()
         h.Free()
      End Function

      ' Best-effort RMD: FUSE-backed servers may keep a transient .fuse_hidden* entry right after DELE.
      Shared Sub RemoveEmptyDirectoryQuietly(pClient As FtpClient, pFolder As String)
         Try
            pClient.RemoveDirectory(pFolder, False)
         Catch ex As Exception
         End Try
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
