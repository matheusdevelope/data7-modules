Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_connection_config
Imports ftp_engine_capabilities
Imports ftp_item_list
Imports ftp_byte_stream
Imports ftp_transfer_context

Namespace ftp_engine

   ' Contract every FTP engine implements (WinINet, native Net.TFTP, external process...).
   ' Rules:
   '  - Paths arrive normalized ("/" separators); relative paths resolve against CurrentDirectory.
   '  - Failures throw FtpException with an engine-neutral Kind; native codes go to NativeCode/ServerResponse.
   '  - Anything not overridden throws FtpException(NotSupported); advertise support through Capabilities.
   '  - The core never references concrete engines; only the composition root does.
   MustInherit Class FtpEngine
      Inherits TTObject

      Private _capabilities As FtpEngineCapabilities

      Sub New()
         MyBase.New()
         me._capabilities = New FtpEngineCapabilities()
      End Sub

      Overridable Function Name() As String
         Name = me.ClassName()
      End Function

      ' Owned by the engine; subclasses adjust the flags in their constructor.
      Function Capabilities() As FtpEngineCapabilities
         Capabilities = me._capabilities
      End Function

      ' ---- connection -------------------------------------------------------------------------

      Overridable Sub Connect(pConfig As FtpConnectionConfig)
         Throw New FtpException(FtpErrorKind.NotSupported(), "Connect", "", FtpErrors.NotSupported("Connect", me.Name()))
      End Sub

      ' Must be safe to call when not connected.
      Overridable Sub Disconnect()
      End Sub

      Overridable Function IsConnected() As Boolean
         IsConnected = False
      End Function

      ' ---- directories ------------------------------------------------------------------------

      Overridable Function CurrentDirectory() As String
         Throw New FtpException(FtpErrorKind.NotSupported(), "CurrentDirectory", "", FtpErrors.NotSupported("CurrentDirectory", me.Name()))
      End Function

      Overridable Sub ChangeDirectory(pPath As String)
         Throw New FtpException(FtpErrorKind.NotSupported(), "ChangeDirectory", "", FtpErrors.NotSupported("ChangeDirectory", me.Name()))
      End Sub

      ' Creates a single level; the core walks the parents.
      Overridable Sub MakeDirectory(pPath As String)
         Throw New FtpException(FtpErrorKind.NotSupported(), "MakeDirectory", "", FtpErrors.NotSupported("MakeDirectory", me.Name()))
      End Sub

      ' Removes an empty directory; the core empties it first when recursive.
      Overridable Sub RemoveDirectory(pPath As String)
         Throw New FtpException(FtpErrorKind.NotSupported(), "RemoveDirectory", "", FtpErrors.NotSupported("RemoveDirectory", me.Name()))
      End Sub

      ' ---- files ------------------------------------------------------------------------------

      Overridable Sub DeleteFile(pPath As String)
         Throw New FtpException(FtpErrorKind.NotSupported(), "DeleteFile", "", FtpErrors.NotSupported("DeleteFile", me.Name()))
      End Sub

      Overridable Sub RenameFile(pFrom As String, pTo As String)
         Throw New FtpException(FtpErrorKind.NotSupported(), "RenameFile", "", FtpErrors.NotSupported("RenameFile", me.Name()))
      End Sub

      ' Entries of pPath (files and directories, without "." and ".."). FullPath must be filled.
      ' pPattern is a hint; the core filters again, so engines may ignore it and return everything.
      Overridable Function ListDirectory(pPath As String, pPattern As String) As FtpItemList
         Throw New FtpException(FtpErrorKind.NotSupported(), "ListDirectory", "", FtpErrors.NotSupported("ListDirectory", me.Name()))
      End Function

      Overridable Function FileSize(pPath As String) As Int64
         Throw New FtpException(FtpErrorKind.NotSupported(), "FileSize", "", FtpErrors.NotSupported("FileSize", me.Name()))
      End Function

      ' ---- streaming (Capabilities.SupportsStreaming) -----------------------------------------

      ' Remote file opened for reading. The caller frees the source (which closes it).
      Overridable Function OpenRead(pPath As String, pMode As FtpTransferMode) As FtpByteSource
         Throw New FtpException(FtpErrorKind.NotSupported(), "OpenRead", "", FtpErrors.NotSupported("OpenRead", me.Name()))
      End Function

      ' Remote file created/truncated for writing. The caller frees the sink (which closes it).
      Overridable Function OpenWrite(pPath As String, pMode As FtpTransferMode) As FtpByteSink
         Throw New FtpException(FtpErrorKind.NotSupported(), "OpenWrite", "", FtpErrors.NotSupported("OpenWrite", me.Name()))
      End Function

      ' ---- resume (Capabilities.SupportsResume) -----------------------------------------------

      ' Remote file opened for reading starting at byte pOffset. The caller frees the source.
      ' Throw FtpException(NotSupported) when the server refuses the offset: the core falls back to a full transfer.
      Overridable Function OpenReadFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSource
         Throw New FtpException(FtpErrorKind.NotSupported(), "OpenReadFrom", "", FtpErrors.NotSupported("OpenReadFrom", me.Name()))
      End Function

      ' Remote file opened for writing starting at byte pOffset (pOffset = current remote size; earlier bytes are kept).
      ' The caller frees the sink. Throw FtpException(NotSupported) when the server refuses the offset.
      Overridable Function OpenWriteFrom(pPath As String, pMode As FtpTransferMode, pOffset As Int64) As FtpByteSink
         Throw New FtpException(FtpErrorKind.NotSupported(), "OpenWriteFrom", "", FtpErrors.NotSupported("OpenWriteFrom", me.Name()))
      End Function

      ' ---- whole-file fallback (engines without streaming) ------------------------------------

      ' Report bytes through pContext.Report and stop when pContext.ShouldCancel() returns True
      ' (throwing FtpException(Cancelled)). Engines without progress may report only at the end.
      Overridable Sub UploadFile(pLocalPath As String, pRemotePath As String, pContext As FtpTransferContext)
         Throw New FtpException(FtpErrorKind.NotSupported(), "UploadFile", "", FtpErrors.NotSupported("UploadFile", me.Name()))
      End Sub

      Overridable Sub DownloadFile(pRemotePath As String, pLocalPath As String, pContext As FtpTransferContext)
         Throw New FtpException(FtpErrorKind.NotSupported(), "DownloadFile", "", FtpErrors.NotSupported("DownloadFile", me.Name()))
      End Sub

      Overrides Sub Dispose()
         If Assigned(me._capabilities) Then
            me._capabilities.Free()
            me._capabilities = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
