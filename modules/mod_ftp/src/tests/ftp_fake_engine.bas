Imports Collections
Imports ftp_enums
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_path
Imports ftp_byte_stream
Imports ftp_memory_streams
Imports ftp_chunk_pump
Imports ftp_connection_config
Imports ftp_transfer_context
Imports ftp_item
Imports ftp_item_list
Imports ftp_local_file_system
Imports ftp_engine
Imports ftp_memory_store
Imports ftp_faulty_streams

Namespace ftp_fake_engine

   ' In-memory FTP server used by the core tests and by FtpEngineContract.
   ' Streaming mode exercises OpenRead/OpenWrite; whole-file mode exercises UploadFile/DownloadFile
   ' (which needs AttachLocal). Transfers touching FailPath fail after the first chunk.
   Class FtpFakeEngine
      Inherits FtpEngine

      ' "" accepts any password.
      ExpectedPassword As String
      FailPath As String
      ' FailPath fails only on the next transfer that touches it (simulates a transient drop).
      FailOnce As Boolean
      ' Connect fails with ConnectionFailed (simulates network down during reconnect).
      Offline As Boolean
      ' OpenReadFrom/OpenWriteFrom throw NotSupported (server without REST).
      RefuseRestart As Boolean
      ConnectCount As Integer
      Private _store As FtpMemoryStore
      Private _connected As Boolean
      Private _cwd As String
      Private _localFs As FtpLocalFileSystem

      Sub New(pStreaming As Boolean)
         MyBase.New()
         me.Capabilities().SupportsStreaming = pStreaming
         me.Capabilities().SupportsProgress = True
         me.Capabilities().SupportsCancel = True
         me.Capabilities().SupportsResume = pStreaming
         me.ExpectedPassword = ""
         me.FailPath = ""
         me.FailOnce = False
         me.Offline = False
         me.RefuseRestart = False
         me.ConnectCount = 0
         me._store = New FtpMemoryStore(False)
         me._store.AddFolder("/")
         me._connected = False
         me._cwd = "/"
         me._localFs = Null
      End Sub

      Overrides Function Name() As String
         If me.Capabilities().SupportsStreaming Then
            Name = "FakeEngine(streaming)"
         Else
            Name = "FakeEngine(whole-file)"
         End If
      End Function

      ' Local disk used by UploadFile/DownloadFile (not owned).
      Sub AttachLocal(pLocalFs As FtpLocalFileSystem)
         me._localFs = pLocalFs
      End Sub

      Function MemoryStore() As FtpMemoryStore
         MemoryStore = me._store
      End Function

      ' ---- connection ---------------------------------------------------------------------

      Overrides Sub Connect(pConfig As FtpConnectionConfig)
         me.ConnectCount = me.ConnectCount + 1
         If me.Offline Or (pConfig.Host = "unreachable") Then
            me._connected = False
            Throw New FtpException(FtpErrorKind.ConnectionFailed(), "Connect", "", "Cannot reach " & pConfig.Host, "12029")
         End If
         If (me.ExpectedPassword <> "") And (pConfig.Password <> me.ExpectedPassword) Then
            Throw New FtpException(FtpErrorKind.AuthenticationFailed(), "Connect", "", "Login incorrect.", "12014", "530 Login incorrect.")
         End If
         me._connected = True
         me._cwd = "/"
      End Sub

      Overrides Sub Disconnect()
         me._connected = False
      End Sub

      Overrides Function IsConnected() As Boolean
         IsConnected = me._connected
      End Function

      ' ---- directories --------------------------------------------------------------------

      Overrides Function CurrentDirectory() As String
         me.RequireConnected("CurrentDirectory")
         CurrentDirectory = me._cwd
      End Function

      Overrides Sub ChangeDirectory(pPath As String)
         me.RequireConnected("ChangeDirectory")
         Dim target As String = me.Resolve(pPath)
         If Not me._store.HasFolder(target) Then
            Throw New FtpException(FtpErrorKind.NotFound(), "ChangeDirectory", target, "No such directory.", "", "550 No such directory.")
         End If
         me._cwd = target
      End Sub

      Overrides Sub MakeDirectory(pPath As String)
         me.RequireConnected("MakeDirectory")
         Dim target As String = me.Resolve(pPath)
         If me._store.HasFolder(target) Or Assigned(me._store.FindFile(target)) Then
            Throw New FtpException(FtpErrorKind.AlreadyExists(), "MakeDirectory", target, "File exists.", "", "550 File exists.")
         End If
         me.RequireFolder(FtpPath.ParentOf(target), "MakeDirectory")
         me._store.AddFolder(target)
      End Sub

      Overrides Sub RemoveDirectory(pPath As String)
         me.RequireConnected("RemoveDirectory")
         Dim target As String = me.Resolve(pPath)
         me.RequireFolder(target, "RemoveDirectory")
         If me.HasChildren(target) Then
            Throw New FtpException(FtpErrorKind.PermissionDenied(), "RemoveDirectory", target, "Directory not empty.", "", "550 Directory not empty.")
         End If
         me._store.RemoveFolder(target)
      End Sub

      ' ---- files --------------------------------------------------------------------------

      Overrides Sub DeleteFile(pPath As String)
         me.RequireConnected("DeleteFile")
         Dim target As String = me.Resolve(pPath)
         me.RequireFile(target, "DeleteFile")
         me._store.RemoveFile(target)
      End Sub

      Overrides Sub RenameFile(pFrom As String, pTo As String)
         me.RequireConnected("RenameFile")
         Dim fromPath As String = me.Resolve(pFrom)
         Dim toPath As String = me.Resolve(pTo)
         If me._store.HasFolder(toPath) Or Assigned(me._store.FindFile(toPath)) Then
            Throw New FtpException(FtpErrorKind.AlreadyExists(), "RenameFile", toPath, "Destination exists.", "", "550 Destination exists.")
         End If
         me.RequireFolder(FtpPath.ParentOf(toPath), "RenameFile")
         Dim entry As FtpMemoryEntry = me._store.FindFile(fromPath)
         If Assigned(entry) Then
            entry.Path = toPath
            entry.Key = me._store.KeyOf(toPath)
            Exit Sub
         End If
         me.RequireFolder(fromPath, "RenameFile")
         me.MoveFolder(fromPath, toPath)
      End Sub

      Overrides Function ListDirectory(pPath As String, pPattern As String) As FtpItemList
         me.RequireConnected("ListDirectory")
         Dim target As String = me.Resolve(pPath)
         me.RequireFolder(target, "ListDirectory")
         Dim result As New FtpItemList()
         Dim i As Integer
         Dim folder As String
         Dim entry As FtpMemoryEntry
         For i = 0 To me._store.FolderCount() - 1
            folder = me._store.FolderAt(i)
            If (folder <> "/") And (FtpPath.ParentOf(folder) = target) Then
               result.Add(New FtpItem(FtpPath.NameOf(folder), folder, FtpItemKind.Directory(), FtpInt64.Zero()))
            End If
         Next
         For i = 0 To me._store.EntryCount() - 1
            entry = me._store.EntryAt(i)
            If entry.Live And (FtpPath.ParentOf(entry.Path) = target) Then
               result.Add(New FtpItem(FtpPath.NameOf(entry.Path), entry.Path, FtpItemKind.File(), FtpInt64.FromLong(entry.Data.Length)))
            End If
         Next
         ListDirectory = result
      End Function

      Overrides Function FileSize(pPath As String) As Int64
         me.RequireConnected("FileSize")
         Dim target As String = me.Resolve(pPath)
         FileSize = FtpInt64.FromLong(me.RequireFile(target, "FileSize").Data.Length)
      End Function

      ' ---- streaming ----------------------------------------------------------------------

      Overrides Function OpenRead(pPath As String, pMode As FtpTransferMode) As FtpByteSource
         me.RequireConnected("OpenRead")
         Dim target As String = me.Resolve(pPath)
         Dim reader As FtpByteSource = New FtpMemorySource(me.RequireFile(target, "OpenRead").Data, False)
         If me.TakeFault(target) Then
            reader = New FtpFaultySource(reader)
         End If
         OpenRead = reader
      End Function

      Overrides Function OpenReadFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSource
         me.RequireConnected("OpenReadFrom")
         Dim target As String = me.Resolve(pPath)
         me.RequireRestart("OpenReadFrom", target)
         Dim memoryReader As New FtpMemorySource(me.RequireFile(target, "OpenReadFrom").Data, False)
         memoryReader.SkipTo(FtpInt64.ToLong(pOffset))
         Dim reader As FtpByteSource = memoryReader
         If me.TakeFault(target) Then
            reader = New FtpFaultySource(reader)
         End If
         OpenReadFrom = reader
      End Function

      Overrides Function OpenWriteFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSink
         me.RequireConnected("OpenWriteFrom")
         Dim target As String = me.Resolve(pPath)
         me.RequireFolder(FtpPath.ParentOf(target), "OpenWriteFrom")
         me.RequireRestart("OpenWriteFrom", target)
         Dim entry As FtpMemoryEntry = me._store.OpenOrPutFile(target)
         Dim keep As Long = FtpInt64.ToLong(pOffset)
         If entry.Data.Length > keep Then
            entry.Data.Length = keep
         End If
         Dim writer As FtpByteSink = New FtpMemorySink(entry.Data)
         If me.TakeFault(target) Then
            writer = New FtpFaultySink(writer)
         End If
         OpenWriteFrom = writer
      End Function

      ' RefuseRestart simulates a server without REST support.
      Private Sub RequireRestart(pOperation As String, pTarget As String)
         If me.RefuseRestart Then
            Throw New FtpException(FtpErrorKind.NotSupported(), pOperation, pTarget, "REST not supported.", "", "502 Command not implemented.")
         End If
      End Sub

      Overrides Function OpenWrite(pPath As String, pMode As FtpTransferMode) As FtpByteSink
         me.RequireConnected("OpenWrite")
         Dim target As String = me.Resolve(pPath)
         me.RequireFolder(FtpPath.ParentOf(target), "OpenWrite")
         Dim writer As FtpByteSink = New FtpMemorySink(me._store.PutFile(target).Data)
         If me.TakeFault(target) Then
            writer = New FtpFaultySink(writer)
         End If
         OpenWrite = writer
      End Function

      ' True when pTarget must fail; consumes the fault when FailOnce is set.
      Private Function TakeFault(pTarget As String) As Boolean
         If (me.FailPath = "") Or (pTarget <> me.FailPath) Then
            TakeFault = False
            Exit Function
         End If
         If me.FailOnce Then
            me.FailPath = ""
            me.FailOnce = False
         End If
         TakeFault = True
      End Function

      ' ---- whole-file ---------------------------------------------------------------------

      Overrides Sub UploadFile(pLocalPath As String, pRemotePath As String, pContext As FtpTransferContext)
         me.RequireConnected("UploadFile")
         Dim reader As FtpByteSource = me._localFs.OpenRead(pLocalPath)
         Dim writer As FtpByteSink = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            writer = me.OpenWrite(pRemotePath, pContext.Mode)
         Catch exOpen As Exception
            errFtp = (exOpen.ClassName() = "FtpException")
            errText = exOpen.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            reader.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         me.Copy(reader, writer, pContext, "UploadFile", pRemotePath)
      End Sub

      Overrides Sub DownloadFile(pRemotePath As String, pLocalPath As String, pContext As FtpTransferContext)
         me.RequireConnected("DownloadFile")
         Dim reader As FtpByteSource = me.OpenRead(pRemotePath, pContext.Mode)
         Dim writer As FtpByteSink = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            writer = me._localFs.OpenWrite(pLocalPath)
         Catch exOpen As Exception
            errFtp = (exOpen.ClassName() = "FtpException")
            errText = exOpen.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            reader.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         me.Copy(reader, writer, pContext, "DownloadFile", pRemotePath)
      End Sub

      ' Frees both streams; throws FtpException(Cancelled) when the context asks to stop.
      Private Sub Copy(pReader As FtpByteSource, pWriter As FtpByteSink, pContext As FtpTransferContext, pOperation As String, pRemotePath As String)
         Dim pumper As New FtpChunkPump(pContext.ChunkSize)
         Dim isDone As Boolean = False
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            isDone = pumper.Run(pReader, pWriter, pContext)
         Catch exCopy As Exception
            errFtp = (exCopy.ClassName() = "FtpException")
            errText = exCopy.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            pumper.Free()
            pWriter.Free()
            pReader.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         pumper.Free()
         pWriter.Free()
         pReader.Free()
         If Not isDone Then
            Throw New FtpException(FtpErrorKind.Cancelled(), pOperation, pRemotePath, "Cancelled by the caller.")
         End If
      End Sub

      ' ---- helpers ------------------------------------------------------------------------

      Private Function Resolve(pPath As String) As String
         Dim target As String = FtpPath.Normalize(pPath)
         If target = "" Then
            Resolve = me._cwd
         ElseIf FtpPath.IsAbsolute(target) Then
            Resolve = target
         Else
            Resolve = FtpPath.Combine(me._cwd, target)
         End If
      End Function

      Private Sub RequireConnected(pOperation As String)
         If Not me._connected Then
            Throw New FtpException(FtpErrorKind.NotConnected(), pOperation, "", "Not connected.")
         End If
      End Sub

      Private Sub RequireFolder(pPath As String, pOperation As String)
         If Not me._store.HasFolder(pPath) Then
            Throw New FtpException(FtpErrorKind.NotFound(), pOperation, pPath, "No such directory.", "", "550 No such directory.")
         End If
      End Sub

      Private Function RequireFile(pPath As String, pOperation As String) As FtpMemoryEntry
         Dim entry As FtpMemoryEntry = me._store.FindFile(pPath)
         If Not Assigned(entry) Then
            Throw New FtpException(FtpErrorKind.NotFound(), pOperation, pPath, "No such file.", "", "550 No such file.")
         End If
         RequireFile = entry
      End Function

      Private Function HasChildren(pFolder As String) As Boolean
         Dim i As Integer
         For i = 0 To me._store.FolderCount() - 1
            If FtpPath.ParentOf(me._store.FolderAt(i)) = pFolder Then
               HasChildren = True
               Exit Function
            End If
         Next
         For i = 0 To me._store.EntryCount() - 1
            If me._store.EntryAt(i).Live And (FtpPath.ParentOf(me._store.EntryAt(i).Path) = pFolder) Then
               HasChildren = True
               Exit Function
            End If
         Next
         HasChildren = False
      End Function

      Private Sub MoveFolder(pSource As String, pTarget As String)
         Dim prefix As String = pSource & "/"
         Dim moved As New StringList()
         Dim i As Integer
         Dim folder As String
         Dim entry As FtpMemoryEntry
         For i = 0 To me._store.FolderCount() - 1
            folder = me._store.FolderAt(i)
            If (folder = pSource) Or (Left(folder, Len(prefix)) = prefix) Then
               moved.Add(folder)
            End If
         Next
         For i = 0 To moved.Count - 1
            me._store.RemoveFolder(moved.Strings(i))
            me._store.AddFolder(pTarget & Mid(moved.Strings(i), Len(pSource) + 1))
         Next
         moved.Free()
         For i = 0 To me._store.EntryCount() - 1
            entry = me._store.EntryAt(i)
            If entry.Live And (Left(entry.Path, Len(prefix)) = prefix) Then
               entry.Path = pTarget & Mid(entry.Path, Len(pSource) + 1)
               entry.Key = me._store.KeyOf(entry.Path)
            End If
         Next
      End Sub

      Overrides Sub Dispose()
         me._localFs = Null
         If Assigned(me._store) Then
            me._store.Free()
            me._store = Null
         End If
         MyBase.Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
