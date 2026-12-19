Imports mod_tobject
Imports ftp_error_info
Imports ftp_path
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_int64
Imports ftp_verify_options
Imports ftp_verify_result
Imports ftp_verify_service
Imports ftp_connection_config
Imports ftp_transfer_options
Imports ftp_transfer_result
Imports ftp_item_list
Imports ftp_list_options
Imports ftp_local_file_system
Imports ftp_engine
Imports ftp_session
Imports ftp_listing_service
Imports ftp_directory_service
Imports ftp_file_service
Imports ftp_transfer_service
Imports ftp_test_harness

Namespace ftp_engine_contract

   ' Behaviour every engine must show through the core services (fake engine in core tests, real engines in live tests).
   ' Nothing passed in is owned. pRemoteDir is created and removed; pLocalDir receives scratch files.
   Class FtpEngineContract
      Inherits TTObject

      Shared Function Run(pEngine As FtpEngine, pConfig As FtpConnectionConfig, pLocalFs As FtpLocalFileSystem, pLocalDir As String, pRemoteDir As String, pHarness As FtpTestHarness) As Boolean
         Dim failedBefore As Integer = pHarness.FailCount
         pHarness.Section("Contract " & pEngine.Name())
         Dim session As New FtpSession(pConfig, pEngine, False)
         Dim listing As New FtpListingService(session)
         Dim dirs As New FtpDirectoryService(session, listing)
         Dim files As New FtpFileService(session, listing)
         Dim transfers As New FtpTransferService(session, listing, dirs, pLocalFs)
         Dim verifier As New FtpVerifyService(session, listing, files, pLocalFs)
         Try
            FtpEngineContract.Exercise(session, listing, dirs, files, transfers, verifier, pLocalFs, pLocalDir, FtpPath.Normalize(pRemoteDir), pHarness)
         Catch ex As Exception
            pHarness.Fail("unexpected exception", FtpErrorInfo.MessageOf(ex))
         End Try
         Try
            session.Disconnect()
         Catch exClose As Exception
         End Try
         verifier.Free()
         transfers.Free()
         files.Free()
         dirs.Free()
         listing.Free()
         session.Free()
         Run = (pHarness.FailCount = failedBefore)
      End Function

      Shared Sub Exercise(pSession As FtpSession, pListing As FtpListingService, pDirs As FtpDirectoryService, pFiles As FtpFileService, pTransfers As FtpTransferService, pVerifier As FtpVerifyService, pLocalFs As FtpLocalFileSystem, pLocalDir As String, pRemoteDir As String, pHarness As FtpTestHarness)
         Dim kindName As String = ""
         Dim result As FtpTransferResult
         Dim entries As FtpItemList
         Dim listOptions As FtpListOptions
         Dim textPath As String = pLocalFs.Combine(pLocalDir, "contract.txt")
         Dim binPath As String = pLocalFs.Combine(pLocalDir, "contract.bin")
         Dim backPath As String = pLocalFs.Combine(pLocalDir, "contract_back.bin")
         Dim textBack As String = pLocalFs.Combine(pLocalDir, "contract_back.txt")
         Dim remoteText As String = FtpPath.Combine(pRemoteDir, "contract.txt")
         Dim remoteBin As String = FtpPath.Combine(pRemoteDir, "sub/deep/contract.bin")
         Dim remoteRenamed As String = FtpPath.Combine(pRemoteDir, "renamed.txt")
         Dim payloadText As String = "Olá FTP, ação 123"
         Dim payload As FtpBuffer = FtpEngineContract.BinaryPayload(3000)
         Dim back As FtpBuffer

         pSession.Connect()
         pHarness.Check(pSession.IsConnected(), "connected")
         Dim startDir As String = pDirs.CurrentDirectory()
         pHarness.Check(startDir <> "", "current directory known")

         If pDirs.Exists(pRemoteDir) Then
            pDirs.RemoveTree(pRemoteDir)
         End If
         pHarness.Check(pDirs.MakeDirectories(FtpPath.Combine(pRemoteDir, "sub/deep")) >= 2, "make directories with parents")
         pHarness.Check(pDirs.Exists(FtpPath.Combine(pRemoteDir, "sub/deep")), "nested directory exists")

         pLocalFs.EnsureDirectory(pLocalDir)
         Dim textData As FtpBuffer = FtpBuffer.FromText(payloadText, FtpBuffer.Utf8CodePage())
         FtpEngineContract.WriteLocal(pLocalFs, textPath, textData)
         textData.Free()
         FtpEngineContract.WriteLocal(pLocalFs, binPath, payload)

         result = pTransfers.Upload(textPath, remoteText, Null)
         pHarness.Check(result.IsCompleted(), "upload text completed")
         pHarness.Equal(result.BytesTransferred.ToString(), pLocalFs.FileSize(textPath).ToString(), "upload text bytes")
         result.Free()

         result = pTransfers.Upload(binPath, remoteBin, Null)
         pHarness.Check(result.IsCompleted(), "upload binary completed")
         result.Free()
         pHarness.Equal(pFiles.FileSize(remoteBin).ToString(), "3000", "remote binary size")

         entries = pListing.ListDirectory(pRemoteDir, "*")
         pHarness.Check(entries.ContainsName("contract.txt"), "listing has file")
         pHarness.Check(entries.ContainsName("sub"), "listing has directory")
         If entries.ContainsName("sub") Then
            pHarness.Check(entries.FindByName("sub").IsDirectory(), "sub is a directory")
         End If
         entries.Free()

         listOptions = New FtpListOptions("*.bin", True)
         listOptions.IncludeDirectories = False
         entries = pListing.Search(pRemoteDir, listOptions)
         pHarness.Equal(CStr(entries.Count()), "1", "recursive search by pattern")
         entries.Free()
         listOptions.Free()

         result = pTransfers.Download(remoteBin, backPath, Null)
         pHarness.Check(result.IsCompleted(), "download binary completed")
         result.Free()
         back = FtpEngineContract.ReadLocal(pLocalFs, backPath)
         pHarness.Check(back.SameBytes(payload), "binary round trip is byte exact")
         back.Free()

         result = pTransfers.Download(remoteText, textBack, Null)
         result.Free()
         back = FtpEngineContract.ReadLocal(pLocalFs, textBack)
         pHarness.Equal(back.ToText(FtpBuffer.Utf8CodePage()), payloadText, "UTF-8 text round trip")
         back.Free()

         If pSession.Capabilities().SupportsStreaming Then
            FtpEngineContract.ExerciseVerify(pVerifier, remoteBin, binPath, pLocalFs, pLocalDir, payload, pHarness)
         End If

         If pSession.Capabilities().HasResume() Then
            FtpEngineContract.ExerciseResume(pTransfers, pFiles, pLocalFs, pLocalDir, pRemoteDir, binPath, payload, pHarness)
         End If

         pFiles.Rename(remoteText, remoteRenamed)
         pHarness.Check(Not pFiles.Exists(remoteText), "rename removes the old name")
         pHarness.Check(pFiles.Exists(remoteRenamed), "rename creates the new name")

         kindName = ""
         Try
            pFiles.DeleteFile(FtpPath.Combine(pRemoteDir, "missing.txt"))
         Catch exMissing As Exception
            kindName = FtpErrorInfo.KindNameOf(exMissing)
         End Try
         pHarness.Equal(kindName, "NotFound", "delete missing file is NotFound")

         pDirs.ChangeDirectory(pRemoteDir)
         pHarness.Equal(FtpPath.Normalize(pDirs.CurrentDirectory()), pRemoteDir, "change directory")
         pHarness.Check(pFiles.Exists("renamed.txt"), "relative path resolves against current directory")
         pDirs.ChangeDirectory(startDir)

         pFiles.DeleteFile(remoteRenamed)
         pHarness.Check(Not pFiles.Exists(remoteRenamed), "delete file")

         pDirs.RemoveTree(pRemoteDir)
         pHarness.Check(Not pDirs.Exists(pRemoteDir), "remove tree")

         payload.Free()
         pLocalFs.DeleteFile(textPath)
         pLocalFs.DeleteFile(binPath)
         pLocalFs.DeleteFile(backPath)
         pLocalFs.DeleteFile(textBack)
      End Sub

      ' Streaming engines: the uploaded 3000-byte binary verifies, a local copy that differs at one byte does not,
      ' and the session still answers afterwards (reading a window and closing early must not desynchronize it).
      Shared Sub ExerciseVerify(pVerifier As FtpVerifyService, pRemoteBin As String, pBinPath As String, pLocalFs As FtpLocalFileSystem, pLocalDir As String, pPayload As FtpBuffer, pHarness As FtpTestHarness)
         Dim badPath As String = pLocalFs.Combine(pLocalDir, "contract_bad.bin")
         Dim bad As New FtpBuffer(pPayload.Length)
         bad.CopyRange(pPayload, 0, pPayload.Length)
         bad.WriteByte(1500, 255 - bad.ReadByte(1500))
         FtpEngineContract.WriteLocal(pLocalFs, badPath, bad)
         bad.Free()
         Dim options As New FtpVerifyOptions()
         options.SampleSize = 256
         options.SampleCount = 4
         Dim verdict As FtpVerifyResult = pVerifier.Verify(pBinPath, pRemoteBin, options)
         pHarness.Check(verdict.Matches, "verify: uploaded file matches")
         pHarness.Equal(CStr(verdict.SamplesChecked), "4", "verify: four windows compared")
         verdict.Free()

         verdict = pVerifier.Verify(badPath, pRemoteBin, options)
         pHarness.Check(verdict.Matches, "verify: a difference between windows needs an extra offset")
         verdict.Free()
         options.AddOffset(FtpInt64.FromLong(1500))
         verdict = pVerifier.Verify(badPath, pRemoteBin, options)
         pHarness.Check(Not verdict.Matches, "verify: extra offset finds the difference")
         pHarness.Equal(verdict.MismatchOffset.ToString(), "1500", "verify: mismatch offset")
         verdict.Free()

         options.AddOffset(FtpInt64.FromLong(700))
         verdict = pVerifier.Verify(pBinPath, pRemoteBin, options)
         pHarness.Check(verdict.Matches, "verify: repeated runs keep matching")
         verdict.Free()
         options.Free()
         pLocalFs.DeleteFile(badPath)
      End Sub

      ' Engines with SupportsResume: upload and download continue a 1000-byte partial copy of pPayload (at pBinPath).
      Shared Sub ExerciseResume(pTransfers As FtpTransferService, pFiles As FtpFileService, pLocalFs As FtpLocalFileSystem, pLocalDir As String, pRemoteDir As String, pBinPath As String, pPayload As FtpBuffer, pHarness As FtpTestHarness)
         Dim headPath As String = pLocalFs.Combine(pLocalDir, "contract_head.bin")
         Dim partialPath As String = pLocalFs.Combine(pLocalDir, "contract_partial.bin")
         Dim remoteResume As String = FtpPath.Combine(pRemoteDir, "resume.bin")
         Dim head As New FtpBuffer(1000)
         head.CopyRange(pPayload, 0, 1000)
         FtpEngineContract.WriteLocal(pLocalFs, headPath, head)
         FtpEngineContract.WriteLocal(pLocalFs, partialPath, head)
         head.Free()
         Dim options As New FtpTransferOptions()
         options.ResumePartial = True
         Dim result As FtpTransferResult = pTransfers.Upload(headPath, remoteResume, Null)
         result.Free()

         result = pTransfers.Upload(pBinPath, remoteResume, options)
         pHarness.Check(result.IsCompleted(), "resumed upload completed")
         pHarness.Equal(result.ResumedFrom.ToString(), "1000", "upload resumed from the remote size")
         result.Free()
         pHarness.Equal(pFiles.FileSize(remoteResume).ToString(), "3000", "resumed upload remote size")

         result = pTransfers.Download(remoteResume, partialPath, options)
         pHarness.Check(result.IsCompleted(), "resumed download completed")
         pHarness.Equal(result.ResumedFrom.ToString(), "1000", "download resumed from the local size")
         result.Free()
         Dim back As FtpBuffer = FtpEngineContract.ReadLocal(pLocalFs, partialPath)
         pHarness.Check(back.SameBytes(pPayload), "resumed upload + download are byte exact")
         back.Free()

         pFiles.DeleteFile(remoteResume)
         options.Free()
         pLocalFs.DeleteFile(headPath)
         pLocalFs.DeleteFile(partialPath)
      End Sub

      ' Bytes 0..255 repeated. Owned by the caller.
      Shared Function BinaryPayload(pSize As Long) As FtpBuffer
         Dim data As New FtpBuffer(pSize)
         Dim i As Long
         For i = 0 To pSize - 1
            data.WriteByte(i, i Mod 256)
         Next
         BinaryPayload = data
      End Function

      ' The caller keeps pData.
      Shared Sub WriteLocal(pLocalFs As FtpLocalFileSystem, pPath As String, pData As FtpBuffer)
         Dim writer As FtpByteSink = pLocalFs.OpenWrite(pPath)
         writer.WriteFrom(pData, pData.Length)
         writer.Free()
      End Sub

      ' Whole file in a new buffer (owned by the caller).
      Shared Function ReadLocal(pLocalFs As FtpLocalFileSystem, pPath As String) As FtpBuffer
         Dim reader As FtpByteSource = pLocalFs.OpenRead(pPath)
         Dim chunk As New FtpBuffer(4096)
         Dim data As New FtpBuffer(4096)
         Dim got As Long = reader.ReadInto(chunk)
         While got > 0
            data.Append(chunk, got)
            got = reader.ReadInto(chunk)
         End While
         chunk.Free()
         reader.Free()
         ReadLocal = data
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
