Imports mod_tobject
Imports ftp_enums
Imports ftp_error_info
Imports ftp_buffer
Imports ftp_item
Imports ftp_test_harness
Imports ftp_wininet_constants
Imports ftp_wininet_api
Imports ftp_wininet_error_mapper
Imports ftp_wininet_find_data_decoder
Imports ftp_wininet_engine_options
Imports ftp_wininet_engine

Namespace ftp_wininet_tests

   ' Offline unit tests for the WinINet engine internals (no network).
   Class FtpWinInetTests
      Inherits TTObject

      Shared Function RunAll() As Boolean
         Dim h As New FtpTestHarness()
         FtpWinInetTests.TestEngineAndOptions(h)
         FtpWinInetTests.TestDecoder(h)
         FtpWinInetTests.TestErrorMapper(h)
         print("FtpWinInetTests: " & h.Summary())
         RunAll = h.Success()
         h.Free()
      End Function

      Shared Sub TestEngineAndOptions(h As FtpTestHarness)
         h.Section("WinINet Engine & Options")
         Dim opts As New FtpWinInetEngineOptions()
         h.Equal(opts.AgentName, "Data7.mod_ftp/1.0", "default agent")
         h.Equal(CStr(opts.CodePage), "65001", "default UTF-8 code page")
         h.Check(opts.UseDirectConnection, "default direct connection")
         h.Check(opts.BypassCache, "default bypass cache")

         opts.AgentName = "CustomAgent/2.0"
         opts.CodePage = 0
         Dim cloned As FtpWinInetEngineOptions = opts.Clone()
         h.Equal(cloned.AgentName, "CustomAgent/2.0", "cloned agent")
         h.Equal(CStr(cloned.CodePage), "0", "cloned code page")
         h.Check(InStr(cloned.ToString(), "CustomAgent/2.0") > 0, "options ToString")

         Dim engine As New FtpWinInetEngine(opts)
         h.Equal(engine.Name(), "WinINet", "engine name")
         h.Check(engine.Capabilities().SupportsStreaming, "supports streaming")
         h.Check(engine.Capabilities().SupportsProgress, "supports progress")
         h.Check(engine.Capabilities().SupportsCancel, "supports cancel")
         h.Check(engine.Capabilities().SupportsMakeDirectory, "supports mkdir")
         h.Check(engine.Capabilities().SupportsRemoveDirectory, "supports rmdir")
         h.Check(engine.Capabilities().SupportsRename, "supports rename")
         h.Check(engine.Capabilities().SupportsFileSize, "supports file size")
         h.Check(engine.Capabilities().SupportsModifiedTime, "supports modified time")
         h.Check(Not engine.Capabilities().SupportsTls, "no TLS on WinINet FTP")
         h.Check(engine.Capabilities().HasResume(), "supports resume (REST)")
         h.Check(Not engine.IsConnected(), "starts disconnected")
         h.Equal(engine.Options().AgentName, "CustomAgent/2.0", "engine owns cloned options")

         Dim kindName As String = ""
         Try
            engine.MakeDirectory("/x")
         Catch ex As Exception
            kindName = FtpErrorInfo.KindNameOf(ex)
         End Try
         h.Equal(kindName, "NotConnected", "disconnected call raises NotConnected")

         engine.Disconnect()
         engine.Free()
         cloned.Free()
         opts.Free()
      End Sub

      Shared Sub TestDecoder(h As FtpTestHarness)
         h.Section("WinINet FindDataDecoder")
         Dim fileBuf As FtpBuffer = FtpWinInetFindDataDecoder.BuildBuffer("relatório_ç.zip", False, 1, 500, FtpBuffer.Utf8CodePage())
         FtpWinInetApi.WriteDateTimeAsFileTime(fileBuf.Pointer() + FtpWinInetConstants.OffsetLastWriteTime(), 2026, 12, 18, 10, 30, 0)
         Dim fileItem As FtpItem = FtpWinInetFindDataDecoder.Decode(fileBuf, "/backups", FtpBuffer.Utf8CodePage())
         h.Equal(fileItem.Name, "relatório_ç.zip", "UTF-8 file name")
         h.Equal(fileItem.FullPath, "/backups/relatório_ç.zip", "file full path")
         h.Check(fileItem.IsFile(), "decoded as file")
         h.Equal(fileItem.Size.ToString(), "4294967796", "64-bit size > 4 GB")
         h.Check(fileItem.HasModifiedAt, "has modified timestamp")
         h.Equal(CStr(fileItem.ModifiedAt.YearOf()), "2026", "modified year")
         h.Equal(CStr(fileItem.ModifiedAt.MonthOf()), "12", "modified month")
         h.Equal(CStr(fileItem.ModifiedAt.DayOf()), "18", "modified day")
         fileItem.Free()
         fileBuf.Free()

         Dim dirBuf As FtpBuffer = FtpWinInetFindDataDecoder.BuildBuffer("subpasta", True, 0, 4096, FtpBuffer.Utf8CodePage())
         Dim dirItem As FtpItem = FtpWinInetFindDataDecoder.Decode(dirBuf, "/", FtpBuffer.Utf8CodePage())
         h.Check(dirItem.IsDirectory(), "decoded as directory")
         h.Equal(dirItem.FullPath, "/subpasta", "directory full path")
         h.Equal(dirItem.Size.ToString(), "0", "directory size is zero")
         h.Check(Not dirItem.HasModifiedAt, "zero FILETIME sets HasModifiedAt = False")
         dirItem.Free()
         dirBuf.Free()

         Dim dotBuf As FtpBuffer = FtpWinInetFindDataDecoder.BuildBuffer("..", True, 0, 0, FtpBuffer.Utf8CodePage())
         Dim dotItem As FtpItem = FtpWinInetFindDataDecoder.Decode(dotBuf, "/backups", FtpBuffer.Utf8CodePage())
         h.Equal(dotItem.Name, "..", "dotdot name preserved for caller filtering")
         dotItem.Free()
         dotBuf.Free()
      End Sub

      Shared Sub TestErrorMapper(h As FtpTestHarness)
         h.Section("WinINet ErrorMapper")
         Dim crlf As String = Chr(13) & Chr(10)
         Dim multi As String = "200 Type set to I" & crlf & "227 Entering Passive Mode" & crlf & "550 /missing.txt: No such file or directory."
         h.Equal(FtpWinInetErrorMapper.LastReplyLine(multi), "550 /missing.txt: No such file or directory.", "last reply line extracted")

         h.Check(FtpWinInetErrorMapper.MapError(12014, "", "Connect").IsValue(FtpErrorKind.AuthenticationFailed()), "12014 -> AuthenticationFailed")
         h.Check(FtpWinInetErrorMapper.MapError(12002, "", "Read").IsValue(FtpErrorKind.Timeout()), "12002 -> Timeout")
         h.Check(FtpWinInetErrorMapper.MapError(12029, "", "Connect").IsValue(FtpErrorKind.ConnectionFailed()), "12029 -> ConnectionFailed")
         h.Check(FtpWinInetErrorMapper.MapError(12007, "", "Connect").IsValue(FtpErrorKind.ConnectionFailed()), "12007 -> ConnectionFailed")
         h.Check(FtpWinInetErrorMapper.MapError(12017, "", "Read").IsValue(FtpErrorKind.Cancelled()), "12017 -> Cancelled")
         h.Check(FtpWinInetErrorMapper.MapError(12031, "", "Write").IsValue(FtpErrorKind.TransferFailed()), "12031 on Write -> TransferFailed")
         h.Check(FtpWinInetErrorMapper.MapError(12003, multi, "DeleteFile").IsValue(FtpErrorKind.NotFound()), "550 no such file -> NotFound")
         h.Check(FtpWinInetErrorMapper.MapError(12003, "550 /dir: File exists.", "MakeDirectory").IsValue(FtpErrorKind.AlreadyExists()), "550 file exists -> AlreadyExists")
         h.Check(FtpWinInetErrorMapper.MapError(12003, "550 /dir: Directory not empty.", "RemoveDirectory").IsValue(FtpErrorKind.PermissionDenied()), "550 not empty -> PermissionDenied")
         h.Check(FtpWinInetErrorMapper.MapError(12003, "530 Login incorrect.", "Connect").IsValue(FtpErrorKind.AuthenticationFailed()), "530 -> AuthenticationFailed")
         h.Check(FtpWinInetErrorMapper.MapError(12003, "553 Permission denied.", "OpenWrite").IsValue(FtpErrorKind.PermissionDenied()), "553 -> PermissionDenied")
         h.Check(FtpWinInetErrorMapper.MapError(12003, "426 Transfer aborted.", "Read").IsValue(FtpErrorKind.TransferFailed()), "426 -> TransferFailed")
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
