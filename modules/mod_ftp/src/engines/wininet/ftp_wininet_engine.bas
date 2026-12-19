Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_int64
Imports ftp_path
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_connection_config
Imports ftp_item
Imports ftp_item_list
Imports ftp_engine
Imports ftp_wininet_constants
Imports ftp_wininet_api
Imports ftp_wininet_error_mapper
Imports ftp_wininet_find_data_decoder
Imports ftp_wininet_streams
Imports ftp_wininet_engine_options

Namespace ftp_wininet_engine

   ' WinINet-backed FTP engine (wininet.dll "...A" APIs with binary-safe FtpBuffer encoding).
   ' Self-contained: deleting src/engines/wininet/ leaves the core compiling.
   Class FtpWinInetEngine
      Inherits FtpEngine

      Private _options As FtpWinInetEngineOptions
      Private _internetHandle As Long
      Private _connectHandle As Long

      Sub New()
         MyBase.New()
         me.Setup(Null)
      End Sub

      Sub New(pOptions As FtpWinInetEngineOptions)
         MyBase.New()
         me.Setup(pOptions)
      End Sub

      Private Sub Setup(pOptions As FtpWinInetEngineOptions)
         me._options = New FtpWinInetEngineOptions(pOptions)
         me._internetHandle = 0
         me._connectHandle = 0
         me.Capabilities().SupportsStreaming = True
         me.Capabilities().SupportsProgress = True
         me.Capabilities().SupportsCancel = True
         me.Capabilities().SupportsMakeDirectory = True
         me.Capabilities().SupportsRemoveDirectory = True
         me.Capabilities().SupportsRename = True
         me.Capabilities().SupportsFileSize = True
         me.Capabilities().SupportsModifiedTime = True
         me.Capabilities().SupportsTls = False
         me.Capabilities().SupportsResume = True
      End Sub

      Overrides Function Name() As String
         Name = "WinINet"
      End Function

      ' Owned by the engine; callers may customize fields before Connect().
      Function Options() As FtpWinInetEngineOptions
         Options = me._options
      End Function

      ' ---- connection ---------------------------------------------------------------------

      Overrides Sub Connect(pConfig As FtpConnectionConfig)
         me.Disconnect()
         Dim accessType As Long = FtpWinInetConstants.OpenTypePreconfig()
         If me._options.UseDirectConnection Then
            accessType = FtpWinInetConstants.OpenTypeDirect()
         End If
         Dim errCode As Long = 0
         Dim resp As String = ""
         Dim kind As FtpErrorKind = Null
         Dim detail As String = ""
         me._internetHandle = FtpWinInetApi.OpenInternet(me._options.AgentName, accessType, me._options.CodePage, errCode)
         If me._internetHandle = 0 Then
            resp = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            kind = FtpWinInetErrorMapper.MapError(errCode, resp, "Connect")
            detail = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "Connect")
            Throw New FtpException(kind, "Connect", "", detail, CStr(errCode), resp)
         End If

         me.ApplyTimeouts(me._internetHandle, pConfig)

         Dim flags As Long = 0
         If pConfig.Passive Then
            flags = FtpWinInetConstants.FlagPassive()
         End If
         me._connectHandle = FtpWinInetApi.ConnectFtp(me._internetHandle, pConfig.Host, pConfig.Port, pConfig.UserName, pConfig.Password, FtpWinInetConstants.ServiceFtp(), flags, me._options.CodePage, errCode)
         If me._connectHandle = 0 Then
            resp = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            FtpWinInetApi.CloseHandle(me._internetHandle)
            me._internetHandle = 0
            kind = FtpWinInetErrorMapper.MapError(errCode, resp, "Connect")
            detail = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "Connect")
            Throw New FtpException(kind, "Connect", "", detail, CStr(errCode), resp)
         End If

         me.ApplyTimeouts(me._connectHandle, pConfig)

         ' Attempt UTF-8 mode (RFC 2640) on UTF-8 sessions; servers that lack OPTS UTF8 simply ignore it.
         If me._options.CodePage = FtpBuffer.Utf8CodePage() Then
            Dim optErr As Long = 0
            FtpWinInetApi.SendCommand(me._connectHandle, "OPTS UTF8 ON", FtpWinInetConstants.TransferTypeAscii(), me._options.CodePage, optErr)
         End If
      End Sub

      Overrides Sub Disconnect()
         If me._connectHandle <> 0 Then
            FtpWinInetApi.CloseHandle(me._connectHandle)
            me._connectHandle = 0
         End If
         If me._internetHandle <> 0 Then
            FtpWinInetApi.CloseHandle(me._internetHandle)
            me._internetHandle = 0
         End If
      End Sub

      Overrides Function IsConnected() As Boolean
         IsConnected = (me._connectHandle <> 0) And (me._internetHandle <> 0)
      End Function

      ' ---- directories --------------------------------------------------------------------

      Overrides Function CurrentDirectory() As String
         me.RequireConnected("CurrentDirectory")
         Dim current As String = ""
         Dim errCode As Long = 0
         If Not FtpWinInetApi.ReadCurrentDirectory(me._connectHandle, me._options.CodePage, current, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "CurrentDirectory")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "CurrentDirectory")
            Throw New FtpException(kind, "CurrentDirectory", "", detail, CStr(errCode), resp)
         End If
         CurrentDirectory = FtpPath.Normalize(current)
      End Function

      Overrides Sub ChangeDirectory(pPath As String)
         me.RequireConnected("ChangeDirectory")
         Dim target As String = FtpPath.Normalize(pPath)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.ChangeCurrentDirectory(me._connectHandle, target, me._options.CodePage, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "ChangeDirectory")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "ChangeDirectory")
            Throw New FtpException(kind, "ChangeDirectory", target, detail, CStr(errCode), resp)
         End If
      End Sub

      Overrides Sub MakeDirectory(pPath As String)
         me.RequireConnected("MakeDirectory")
         Dim target As String = FtpPath.Normalize(pPath)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.MakeRemoteDirectory(me._connectHandle, target, me._options.CodePage, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "MakeDirectory")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "MakeDirectory")
            Throw New FtpException(kind, "MakeDirectory", target, detail, CStr(errCode), resp)
         End If
      End Sub

      Overrides Sub RemoveDirectory(pPath As String)
         me.RequireConnected("RemoveDirectory")
         Dim target As String = FtpPath.Normalize(pPath)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.RemoveRemoteDirectory(me._connectHandle, target, me._options.CodePage, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "RemoveDirectory")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "RemoveDirectory")
            Throw New FtpException(kind, "RemoveDirectory", target, detail, CStr(errCode), resp)
         End If
      End Sub

      ' ---- files --------------------------------------------------------------------------

      Overrides Sub DeleteFile(pPath As String)
         me.RequireConnected("DeleteFile")
         Dim target As String = FtpPath.Normalize(pPath)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.DeleteRemoteFile(me._connectHandle, target, me._options.CodePage, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "DeleteFile")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "DeleteFile")
            Throw New FtpException(kind, "DeleteFile", target, detail, CStr(errCode), resp)
         End If
      End Sub

      Overrides Sub RenameFile(pFrom As String, pTo As String)
         me.RequireConnected("RenameFile")
         Dim fromPath As String = FtpPath.Normalize(pFrom)
         Dim toPath As String = FtpPath.Normalize(pTo)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.RenameRemoteFile(me._connectHandle, fromPath, toPath, me._options.CodePage, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "RenameFile")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "RenameFile")
            Throw New FtpException(kind, "RenameFile", fromPath, detail, CStr(errCode), resp)
         End If
      End Sub

      Overrides Function ListDirectory(pPath As String, pPattern As String) As FtpItemList
         me.RequireConnected("ListDirectory")
         Dim savedDir As String = me.CurrentDirectory()
         Dim folder As String = FtpPath.Normalize(pPath)
         If folder = "" Then
            folder = savedDir
         ElseIf Not FtpPath.IsAbsolute(folder) Then
            folder = FtpPath.Combine(savedDir, folder)
         End If

         Dim errCode As Long = 0
         Dim resp As String = ""
         Dim kind As FtpErrorKind = Null
         Dim detail As String = ""
         If folder <> savedDir Then
            If Not FtpWinInetApi.ChangeCurrentDirectory(me._connectHandle, folder, me._options.CodePage, errCode) Then
               resp = FtpWinInetApi.LastServerResponse(me._options.CodePage)
               kind = FtpWinInetErrorMapper.MapError(errCode, resp, "ListDirectory")
               detail = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "ListDirectory")
               Throw New FtpException(kind, "ListDirectory", folder, detail, CStr(errCode), resp)
            End If
         End If

         Dim findBuf As New FtpBuffer(FtpWinInetConstants.FindDataSize())
         Dim result As New FtpItemList()
         Dim findFlags As Long = FtpWinInetConstants.FlagDontCache()
         If me._options.BypassCache Then
            findFlags = FtpWinInetConstants.FlagReload()
         End If

         Dim findHandle As Long = FtpWinInetApi.FindFirst(me._connectHandle, "", findBuf, findFlags, me._options.CodePage, errCode)
         Dim nextErr As Long = 0
         Dim restoreErr As Long = 0
         Dim decoded As FtpItem = Null
         If findHandle <> 0 Then
            decoded = FtpWinInetFindDataDecoder.Decode(findBuf, folder, me._options.CodePage)
            If me.IsRealName(decoded.Name) Then
               result.Add(decoded)
            Else
               decoded.Free()
            End If
            While FtpWinInetApi.FindNext(findHandle, findBuf, nextErr)
               decoded = FtpWinInetFindDataDecoder.Decode(findBuf, folder, me._options.CodePage)
               If me.IsRealName(decoded.Name) Then
                  result.Add(decoded)
               Else
                  decoded.Free()
               End If
            End While
            FtpWinInetApi.CloseHandle(findHandle)
            If (nextErr <> 0) And (nextErr <> FtpWinInetConstants.ErrorNoMoreFiles()) Then
               resp = FtpWinInetApi.LastServerResponse(me._options.CodePage)
               findBuf.Free()
               result.Free()
               If folder <> savedDir Then
                  FtpWinInetApi.ChangeCurrentDirectory(me._connectHandle, savedDir, me._options.CodePage, restoreErr)
               End If
               kind = FtpWinInetErrorMapper.MapError(nextErr, resp, "ListDirectory")
               detail = FtpWinInetErrorMapper.BuildDetail(nextErr, resp, "ListDirectory")
               Throw New FtpException(kind, "ListDirectory", folder, detail, CStr(nextErr), resp)
            End If
         ElseIf (errCode <> 0) And (errCode <> FtpWinInetConstants.ErrorNoMoreFiles()) Then
            resp = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            findBuf.Free()
            result.Free()
            If folder <> savedDir Then
               FtpWinInetApi.ChangeCurrentDirectory(me._connectHandle, savedDir, me._options.CodePage, restoreErr)
            End If
            kind = FtpWinInetErrorMapper.MapError(errCode, resp, "ListDirectory")
            detail = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "ListDirectory")
            Throw New FtpException(kind, "ListDirectory", folder, detail, CStr(errCode), resp)
         End If

         findBuf.Free()
         If folder <> savedDir Then
            FtpWinInetApi.ChangeCurrentDirectory(me._connectHandle, savedDir, me._options.CodePage, restoreErr)
         End If
         ListDirectory = result
      End Function

      Overrides Function FileSize(pPath As String) As Int64
         me.RequireConnected("FileSize")
         Dim target As String = me.ResolveAgainstCurrent(pPath)
         Dim cmdErr As Long = 0
         Dim parsedSize As Int64 = FtpInt64.Zero()
         ' SIZE is defined in bytes only for TYPE I (ProFTPD answers 550 in ASCII); WinINet sends the
         ' TYPE of every transfer itself, so switching here does not leak into later transfers.
         FtpWinInetApi.SendCommand(me._connectHandle, "TYPE I", FtpWinInetConstants.TransferTypeBinary(), me._options.CodePage, cmdErr)
         If FtpWinInetApi.SendCommand(me._connectHandle, "SIZE " & target, FtpWinInetConstants.TransferTypeBinary(), me._options.CodePage, cmdErr) Then
            Dim sizeText As String = me.ExtractSizeReply(FtpWinInetApi.LastServerResponse(me._options.CodePage))
            If sizeText <> "" Then
               parsedSize = FtpInt64.Parse(sizeText)
               FileSize = parsedSize
               Exit Function
            End If
         End If

         Dim parentFolder As String = FtpPath.ParentOf(target)
         If parentFolder = "" Then
            parentFolder = "/"
         End If
         Dim entries As FtpItemList = me.ListDirectory(parentFolder, "*")
         Dim hit As FtpItem = entries.FindByName(FtpPath.NameOf(target))
         Dim foundFile As Boolean = False
         If Assigned(hit) Then
            If hit.IsFile() Then
               parsedSize = hit.Size
               foundFile = True
            End If
         End If
         entries.Free()
         If Not foundFile Then
            Throw New FtpException(FtpErrorKind.NotFound(), "FileSize", target, FtpErrors.RemoteNotFound(target))
         End If
         FileSize = parsedSize
      End Function

      ' ---- streaming ----------------------------------------------------------------------

      Overrides Function OpenRead(pPath As String, pMode As FtpTransferMode) As FtpByteSource
         me.RequireConnected("OpenRead")
         Dim target As String = me.ResolveAgainstCurrent(pPath)
         Dim flags As Long = me.TransferFlags(pMode)
         If me._options.BypassCache Then
            flags = flags Or FtpWinInetConstants.FlagReload()
         End If
         Dim errCode As Long = 0
         Dim handle As Long = FtpWinInetApi.OpenRemoteFile(me._connectHandle, target, FtpWinInetConstants.GenericRead(), flags, me._options.CodePage, errCode)
         If handle = 0 Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "OpenRead")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "OpenRead")
            Throw New FtpException(kind, "OpenRead", target, detail, CStr(errCode), resp)
         End If
         OpenRead = New FtpWinInetSource(handle, target, me._options.CodePage)
      End Function

      Overrides Function OpenWrite(pPath As String, pMode As FtpTransferMode) As FtpByteSink
         me.RequireConnected("OpenWrite")
         Dim target As String = me.ResolveAgainstCurrent(pPath)
         Dim flags As Long = me.TransferFlags(pMode) Or FtpWinInetConstants.FlagDontCache()
         Dim errCode As Long = 0
         Dim handle As Long = FtpWinInetApi.OpenRemoteFile(me._connectHandle, target, FtpWinInetConstants.GenericWrite(), flags, me._options.CodePage, errCode)
         If handle = 0 Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "OpenWrite")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "OpenWrite")
            Throw New FtpException(kind, "OpenWrite", target, detail, CStr(errCode), resp)
         End If
         OpenWrite = New FtpWinInetSink(handle, target, me._options.CodePage)
      End Function

      ' REST <offset> followed by FtpOpenFile (RETR). FtpCommand data handles are avoided on purpose:
      ' WinINet never reads their final 226 reply, which leaves every later command one reply behind.
      Overrides Function OpenReadFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSource
         If pOffset <= 0 Then
            OpenReadFrom = me.OpenRead(pPath, pMode)
            Exit Function
         End If
         me.RequireConnected("OpenReadFrom")
         Dim target As String = me.ResolveAgainstCurrent(pPath)
         me.SendRestart("OpenReadFrom", target, pOffset)
         Dim flags As Long = me.TransferFlags(pMode)
         If me._options.BypassCache Then
            flags = flags Or FtpWinInetConstants.FlagReload()
         End If
         Dim errCode As Long = 0
         Dim handle As Long = FtpWinInetApi.OpenRemoteFile(me._connectHandle, target, FtpWinInetConstants.GenericRead(), flags, me._options.CodePage, errCode)
         If handle = 0 Then
            me.RaiseResumeFailure("OpenReadFrom", target, errCode)
         End If
         OpenReadFrom = New FtpWinInetSource(handle, target, me._options.CodePage)
      End Function

      ' REST <offset> followed by FtpOpenFile (STOR): the server keeps the first pOffset bytes.
      ' Needs REST+STOR support on the server (ProFTPD: AllowStoreRestart on).
      Overrides Function OpenWriteFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSink
         If pOffset <= 0 Then
            OpenWriteFrom = me.OpenWrite(pPath, pMode)
            Exit Function
         End If
         me.RequireConnected("OpenWriteFrom")
         Dim target As String = me.ResolveAgainstCurrent(pPath)
         me.SendRestart("OpenWriteFrom", target, pOffset)
         Dim flags As Long = me.TransferFlags(pMode) Or FtpWinInetConstants.FlagDontCache()
         Dim errCode As Long = 0
         Dim handle As Long = FtpWinInetApi.OpenRemoteFile(me._connectHandle, target, FtpWinInetConstants.GenericWrite(), flags, me._options.CodePage, errCode)
         If handle = 0 Then
            me.RaiseResumeFailure("OpenWriteFrom", target, errCode)
         End If
         OpenWriteFrom = New FtpWinInetSink(handle, target, me._options.CodePage)
      End Function

      ' Servers evaluate REST against the current TYPE (ProFTPD refuses it in ASCII), and WinINet only sends
      ' TYPE I together with the transfer command, so binary mode is set explicitly first.
      Private Sub SendRestart(pOperation As String, pTarget As String, pOffset As Int64)
         Dim errCode As Long = 0
         If Not FtpWinInetApi.SendCommand(me._connectHandle, "TYPE I", FtpWinInetConstants.TransferTypeBinary(), me._options.CodePage, errCode) Then
            me.RaiseResumeFailure(pOperation, pTarget, errCode)
         End If
         Dim restCommand As String = "REST " & pOffset.ToString()
         If Not FtpWinInetApi.SendCommand(me._connectHandle, restCommand, FtpWinInetConstants.TransferTypeBinary(), me._options.CodePage, errCode) Then
            me.RaiseResumeFailure(pOperation, pTarget, errCode)
         End If
      End Sub

      ' Connection-level failures keep their kind (the core may retry); anything else means the server
      ' refused the offset and becomes NotSupported (the core falls back to a full transfer).
      Private Sub RaiseResumeFailure(pOperation As String, pTarget As String, pErrCode As Long)
         Dim resp As String = FtpWinInetApi.LastServerResponse(me._options.CodePage)
         Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(pErrCode, resp, pOperation)
         Dim detail As String = FtpWinInetErrorMapper.BuildDetail(pErrCode, resp, pOperation)
         Dim resetErr As Long = 0
         If Not (kind.IsValue(FtpErrorKind.ConnectionFailed()) Or kind.IsValue(FtpErrorKind.Timeout()) Or kind.IsValue(FtpErrorKind.NotConnected())) Then
            FtpWinInetApi.SendCommand(me._connectHandle, "REST 0", FtpWinInetConstants.TransferTypeBinary(), me._options.CodePage, resetErr)
            kind = FtpErrorKind.NotSupported()
         End If
         Throw New FtpException(kind, pOperation, pTarget, detail, CStr(pErrCode), resp)
      End Sub

      ' ---- helpers ------------------------------------------------------------------------

      Private Sub ApplyTimeouts(pHandle As Long, pConfig As FtpConnectionConfig)
         If pConfig.ConnectTimeoutMs > 0 Then
            FtpWinInetApi.SetTimeoutOption(pHandle, FtpWinInetConstants.OptionConnectTimeout(), pConfig.ConnectTimeoutMs)
         End If
         If pConfig.SendTimeoutMs > 0 Then
            FtpWinInetApi.SetTimeoutOption(pHandle, FtpWinInetConstants.OptionSendTimeout(), pConfig.SendTimeoutMs)
         End If
         If pConfig.ReceiveTimeoutMs > 0 Then
            FtpWinInetApi.SetTimeoutOption(pHandle, FtpWinInetConstants.OptionReceiveTimeout(), pConfig.ReceiveTimeoutMs)
         End If
      End Sub

      Private Sub RequireConnected(pOperation As String)
         If Not me.IsConnected() Then
            Throw New FtpException(FtpErrorKind.NotConnected(), pOperation, "", FtpErrors.NotConnected())
         End If
      End Sub

      Private Function ResolveAgainstCurrent(pPath As String) As String
         Dim target As String = FtpPath.Normalize(pPath)
         If FtpPath.IsAbsolute(target) Then
            ResolveAgainstCurrent = target
         Else
            ResolveAgainstCurrent = FtpPath.Combine(me.CurrentDirectory(), target)
         End If
      End Function

      Private Function TransferFlags(pMode As FtpTransferMode) As Long
         If Assigned(pMode) And pMode.IsValue(FtpTransferMode.Ascii()) Then
            TransferFlags = FtpWinInetConstants.TransferTypeAscii()
         Else
            TransferFlags = FtpWinInetConstants.TransferTypeBinary()
         End If
      End Function

      Private Function IsRealName(pName As String) As Boolean
         IsRealName = (pName <> "") And (pName <> ".") And (pName <> "..")
      End Function

      Private Function ExtractSizeReply(pResponse As String) As String
         Dim lastLine As String = FtpWinInetErrorMapper.LastReplyLine(pResponse)
         If Left(lastLine, 4) = "213 " Then
            ExtractSizeReply = Trim(Mid(lastLine, 5, Len(lastLine)))
         Else
            ExtractSizeReply = ""
         End If
      End Function

      Overrides Sub Dispose()
         me.Disconnect()
         If Assigned(me._options) Then
            me._options.Free()
            me._options = Null
         End If
         MyBase.Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
