Imports Collections
Imports TFile
Imports TDirectory
Imports TPath
Imports mod_tobject
Imports ftp_enums
Imports ftp_error_info
Imports ftp_int64
Imports ftp_path
Imports ftp_buffer
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_control
Imports ftp_transfer_result
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_transfer_report
Imports ftp_win32_local_file_system
Imports ftp_client
Imports ftp_test_harness
Imports ftp_progress_hook
Imports ftp_engine_contract
Imports ftp_wininet_engine
Imports ftp_wininet_api

Namespace ftp_wininet_live_tests

   ' Integration tests for FtpWinInetEngine against a real FTP server.
   ' Reads key=value pairs from ftp_live.settings (Host, Port, UserName, Password, RemoteRoot).
   ' Skips cleanly (returns True) when ftp_live.settings is absent or Enabled=false.
   Class FtpWinInetLiveTests
      Inherits TTObject

      Shared Function RunAll(pSettingsPath As String = "") As Boolean
         Dim settingsFile As String = FtpWinInetLiveTests.LocateSettings(pSettingsPath)
         If settingsFile = "" Then
            print("FtpWinInetLiveTests: skipped (ftp_live.settings not found)")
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
         pairs.Free()

         If (enabledText = "false") Or (enabledText = "0") Or (host = "") Then
            print("FtpWinInetLiveTests: skipped (disabled or empty Host in " & settingsFile & ")")
            RunAll = True
            Exit Function
         End If

         Dim h As New FtpTestHarness()
         Dim portNum As Integer = CInt(FtpInt64.Parse(portText).ToString())
         If portNum <= 0 Then
            portNum = 21
         End If
         Dim cfg As New FtpConnectionConfig(host, userName, password, portNum)
         cfg.Passive = (passiveText <> "false") And (passiveText <> "0")

         Dim localRoot As String = TPath.Combine(TPath.GetTempPath(), "mod_ftp_wininet_live")
         If TDirectory.Exists(localRoot) Then
            TDirectory.Delete(localRoot, True)
         End If
         TDirectory.EnsureDirectory(localRoot)

         Dim localFs As New FtpWin32LocalFileSystem()
         Dim contractEngine As New FtpWinInetEngine()
         FtpEngineContract.Run(contractEngine, cfg, localFs, TPath.Combine(localRoot, "contract"), FtpPath.Combine(remoteRoot, "contract"), h)
         contractEngine.Free()
         localFs.Free()

         FtpWinInetLiveTests.TestAuthFailure(h, cfg)
         FtpWinInetLiveTests.TestStreamingAndFolders(h, cfg, localRoot, remoteRoot)

         If TDirectory.Exists(localRoot) Then
            TDirectory.Delete(localRoot, True)
         End If
         cfg.Free()

         print("FtpWinInetLiveTests: " & h.Summary())
         RunAll = h.Success()
         h.Free()
      End Function

      Shared Sub TestAuthFailure(h As FtpTestHarness, pValidConfig As FtpConnectionConfig)
         h.Section("WinINet Live Auth")
         Dim badCfg As FtpConnectionConfig = pValidConfig.Clone()
         badCfg.Password = pValidConfig.Password & "_wrong_pw"
         Dim client As New FtpClient(badCfg, New FtpWinInetEngine())
         Dim kindName As String = ""
         Try
            client.Connect()
         Catch ex As Exception
            kindName = FtpErrorInfo.KindNameOf(ex)
         End Try
         h.Equal(kindName, "AuthenticationFailed", "bad password maps to AuthenticationFailed")
         h.Check(Not client.IsConnected(), "client stays disconnected")
         client.Free()
      End Sub

      Shared Sub TestStreamingAndFolders(h As FtpTestHarness, pConfig As FtpConnectionConfig, pLocalRoot As String, pRemoteRoot As String)
         h.Section("WinINet Live Streaming & Folders")
         Dim client As New FtpClient(pConfig.Clone(), New FtpWinInetEngine())
         Dim localFs As New FtpWin32LocalFileSystem()
         Dim hook As New FtpProgressHook()
         Dim cancelControl As New FtpTransferControl()
         Dim opts As New FtpTransferOptions()
         Dim payload As FtpBuffer = FtpEngineContract.BinaryPayload(131072)
         Dim srcBin As String = TPath.Combine(pLocalRoot, "stream_128k.bin")
         Dim dstBin As String = TPath.Combine(pLocalRoot, "stream_128k_back.bin")
         Dim treeSrc As String = TPath.Combine(pLocalRoot, "tree_src")
         Dim treeDst As String = TPath.Combine(pLocalRoot, "tree_dst")
         Dim remoteWork As String = FtpPath.Combine(pRemoteRoot, "work")
         Dim result As FtpTransferResult = Null
         Dim report As FtpTransferReport = Null
         Dim readBack As FtpBuffer = Null
         Dim verifyOpts As New FtpVerifyOptions()
         Dim verdict As FtpVerifyResult = Null
         Dim badPayload As New FtpBuffer(payload.Length)
         Dim badBin As String = TPath.Combine(pLocalRoot, "stream_128k_bad.bin")
         Dim sizeReply As String = ""
         Dim asciiOpts As New FtpTransferOptions()
         Dim asciiText As String = "linha 1" & Chr(13) & Chr(10) & "linha 2" & Chr(13) & Chr(10)
         Dim asciiSrc As String = TPath.Combine(pLocalRoot, "ascii_src.txt")
         Dim asciiDst As String = TPath.Combine(pLocalRoot, "ascii_back.txt")
         Dim asciiRemote As String = FtpPath.Combine(pRemoteRoot, "work/ascii/lines.txt")

         Try
            client.Connect()
            If client.DirectoryExists(remoteWork) Then
               client.RemoveDirectory(remoteWork, True)
            End If

            ' 128 KB binary round-trip with chunked progress.
            FtpEngineContract.WriteLocal(localFs, srcBin, payload)
            opts.ChunkSize = 16384
            opts.ProgressIntervalMs = 0
            opts.OnProgress = hook.OnProgress
            result = client.Upload(srcBin, FtpPath.Combine(remoteWork, "bin/stream_128k.bin"), opts)
            h.Check(result.IsCompleted(), "live 128 KB upload completed")
            h.Equal(result.BytesTransferred.ToString(), "131072", "live 128 KB upload bytes")
            h.Check(hook.Events >= 4, "live progress events emitted")
            h.Equal(CStr(hook.LastPercent), "100", "live progress reaches 100%")
            result.Free()

            result = client.Download(FtpPath.Combine(remoteWork, "bin/stream_128k.bin"), dstBin, Null)
            h.Check(result.IsCompleted(), "live 128 KB download completed")
            result.Free()
            readBack = FtpEngineContract.ReadLocal(localFs, dstBin)
            h.Check(readBack.SameBytes(payload), "live 128 KB binary round-trip exact")
            readBack.Free()

            ' Integrity check without downloading: windows are read back with REST and compared with the local file.
            verifyOpts.SampleSize = 4096
            verifyOpts.SampleCount = 6
            verdict = client.Verify(srcBin, FtpPath.Combine(remoteWork, "bin/stream_128k.bin"), verifyOpts)
            h.Check(verdict.Matches, "live verify: uploaded file matches")
            h.Equal(CStr(verdict.SamplesChecked), "6", "live verify: six windows compared")
            h.Check(Not verdict.CoversWholeFile, "live verify: sparse samples")
            h.Check(Not verdict.LimitedByEngine, "live verify: server seeks with REST")
            verdict.Free()
            h.Equal(client.FileSize(FtpPath.Combine(remoteWork, "bin/stream_128k.bin")).ToString(), "131072", "live verify: session in sync after early closes")
            h.Check(client.CurrentDirectory() <> "", "live verify: control channel still answers")

            badPayload.CopyRange(payload, 0, payload.Length)
            badPayload.WriteByte(70000, 255 - badPayload.ReadByte(70000))
            FtpEngineContract.WriteLocal(localFs, badBin, badPayload)
            verdict = client.Verify(badBin, FtpPath.Combine(remoteWork, "bin/stream_128k.bin"), verifyOpts)
            h.Check(verdict.Matches, "live verify: difference between windows is only seen with an extra offset")
            verdict.Free()
            verifyOpts.AddOffset(FtpInt64.FromLong(70000))
            verdict = client.Verify(badBin, FtpPath.Combine(remoteWork, "bin/stream_128k.bin"), verifyOpts)
            h.Check(Not verdict.Matches, "live verify: extra offset finds the corrupted byte")
            h.Equal(verdict.MismatchOffset.ToString(), "70000", "live verify: mismatch offset")
            verdict.Free()

            ' Cooperative cancellation mid-upload.
            hook.Reset()
            hook.Control = cancelControl
            hook.CancelAtEvent = 2
            opts.Control = cancelControl
            opts.OnProgress = hook.OnProgress
            result = client.Upload(srcBin, FtpPath.Combine(remoteWork, "bin/cancelled.bin"), opts)
            h.Check(result.IsCancelled(), "live upload cancelled mid-stream")
            h.Check(cancelControl.WasCancelled(), "live control marked cancelled")
            h.Check(Not client.FileExists(FtpPath.Combine(remoteWork, "bin/cancelled.bin")), "live partial remote file deleted")
            result.Free()

            ' Pause mid-upload (data connection held open), then continue from the callback.
            hook.Reset()
            cancelControl.Reset()
            hook.PauseAtEvent = 2
            hook.ContinueAfterPausedEvents = 5
            result = client.Upload(srcBin, FtpPath.Combine(remoteWork, "bin/paused.bin"), opts)
            h.Check(result.IsCompleted(), "live paused upload completed after continue")
            h.Check(hook.PausedEvents >= 5, "live progress flows while paused")
            result.Free()
            h.Equal(client.FileSize(FtpPath.Combine(remoteWork, "bin/paused.bin")).ToString(), "131072", "live paused upload size")
            sizeReply = Trim(FtpWinInetApi.LastServerResponse(65001))
            h.Equal(Left(sizeReply, 3), "213", "live FileSize answered by SIZE (no listing fallback)")
            opts.Control = Null
            opts.OnProgress = Null

            ' An ASCII transfer right after FileSize (which switches to TYPE I) still runs in ASCII.
            TFile.WriteAllText(asciiSrc, asciiText)
            asciiOpts.Mode = FtpTransferMode.Ascii()
            result = client.Upload(asciiSrc, asciiRemote, asciiOpts)
            h.Check(result.IsCompleted(), "live ASCII upload completed")
            result.Free()
            print("ASCII upload stored " & client.FileSize(asciiRemote).ToString() & " bytes on the server (local " & CStr(Len(asciiText)) & " chars)")
            result = client.Download(asciiRemote, asciiDst, asciiOpts)
            h.Check(result.IsCompleted(), "live ASCII download completed")
            result.Free()
            h.Equal(TFile.ReadAllText(asciiDst), asciiText, "live ASCII round-trip after FileSize")

            ' Recursive folder upload and download with UTF-8 names and empty subfolder.
            TDirectory.EnsureDirectory(TPath.Combine(treeSrc, "relatório ç\deep"))
            TDirectory.EnsureDirectory(TPath.Combine(treeSrc, "empty_sub"))
            TFile.WriteAllText(TPath.Combine(treeSrc, "root.txt"), "root-text")
            TFile.WriteAllText(TPath.Combine(treeSrc, "relatório ç\nota.txt"), "ação-utf8")
            Dim miniPayload As FtpBuffer = FtpEngineContract.BinaryPayload(1500)
            FtpEngineContract.WriteLocal(localFs, TPath.Combine(treeSrc, "relatório ç\deep\mini.bin"), miniPayload)
            miniPayload.Free()
            report = client.UploadFolder(treeSrc, FtpPath.Combine(remoteWork, "folder"), Null)
            h.Check(report.IsSuccess(), "live folder upload succeeded")
            h.Equal(CStr(report.CompletedCount()), "3", "live folder upload count")
            report.Free()
            h.Check(client.DirectoryExists(FtpPath.Combine(remoteWork, "folder/empty_sub")), "live empty subfolder created remotely")

            report = client.DownloadFolder(FtpPath.Combine(remoteWork, "folder"), treeDst, Null)
            h.Check(report.IsSuccess(), "live folder download succeeded")
            h.Equal(CStr(report.CompletedCount()), "3", "live folder download count")
            report.Free()
            h.Equal(TFile.ReadAllText(TPath.Combine(treeDst, "relatório ç\nota.txt")), "ação-utf8", "live UTF-8 subfolder & content round-trip")
            h.Check(TDirectory.Exists(TPath.Combine(treeDst, "empty_sub")), "live empty subfolder restored locally")

            client.RemoveDirectory(remoteWork, True)
            h.Check(Not client.DirectoryExists(remoteWork), "live cleanup removed the work folder")
            client.Disconnect()
         Catch ex As Exception
            h.Fail("live unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try

         badPayload.Free()
         asciiOpts.Free()
         verifyOpts.Free()
         payload.Free()
         opts.Free()
         cancelControl.Free()
         hook.Free()
         localFs.Free()
         client.Free()
      End Sub

      Shared Function LocateSettings(pExplicit As String) As String
         If (Trim(pExplicit) <> "") And TFile.Exists(pExplicit) Then
            LocateSettings = pExplicit
            Exit Function
         End If
         Dim cwdCandidate As String = TPath.Combine(TDirectory.GetCurrentDirectory(), "ftp_live.settings")
         If TFile.Exists(cwdCandidate) Then
            LocateSettings = cwdCandidate
            Exit Function
         End If
         LocateSettings = ""
      End Function

      Shared Function ReadSetting(pLines As StringList, pKey As String, pDefault As String) As String
         Dim wanted As String = LCase(Trim(pKey)) & "="
         Dim i As Integer
         Dim lineText As String
         For i = 0 To pLines.Count - 1
            lineText = Trim(pLines.Strings(i))
            If (lineText <> "") And (Left(lineText, 1) <> "#") And (Left(lineText, 1) <> ";") Then
               If LCase(Left(lineText, Len(wanted))) = wanted Then
                  ReadSetting = Mid(lineText, Len(wanted) + 1, Len(lineText))
                  Exit Function
               End If
            End If
         Next
         ReadSetting = pDefault
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
