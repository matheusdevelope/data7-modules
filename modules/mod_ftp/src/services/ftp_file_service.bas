Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_item
Imports ftp_session
Imports ftp_listing_service

Namespace ftp_file_service

   ' Remote file operations (delete, rename, size, existence).
   Class FtpFileService
      Inherits TTObject

      Private _session As FtpSession
      Private _listing As FtpListingService

      Sub New(pSession As FtpSession, pListing As FtpListingService)
         MyBase.New()
         me._session = pSession
         me._listing = pListing
      End Sub

      Function Exists(pPath As String) As Boolean
         Exists = me._listing.FileExists(pPath)
      End Function

      ' Clone of the remote item (file or directory), or Null when missing. Owned by the caller.
      Function Find(pPath As String) As FtpItem
         Find = me._listing.Find(pPath)
      End Function

      Sub DeleteFile(pPath As String)
         me._session.EnsureConnected("DeleteFile")
         me.RequirePath(pPath, "DeleteFile")
         me._session.Engine().DeleteFile(me._listing.Resolve(pPath))
      End Sub

      ' Renames or moves a file or directory.
      Sub Rename(pFromPath As String, pToPath As String)
         me._session.EnsureConnected("Rename")
         me.RequirePath(pFromPath, "Rename")
         me.RequirePath(pToPath, "Rename")
         If Not me._session.Capabilities().SupportsRename Then
            Throw New FtpException(FtpErrorKind.NotSupported(), "Rename", pFromPath, FtpErrors.NotSupported("Rename", me._session.EngineName()))
         End If
         me._session.Engine().RenameFile(me._listing.Resolve(pFromPath), me._listing.Resolve(pToPath))
      End Sub

      ' Uses the engine SIZE support when available, otherwise the directory listing.
      Function FileSize(pPath As String) As Int64
         me._session.EnsureConnected("FileSize")
         me.RequirePath(pPath, "FileSize")
         Dim fullPath As String = me._listing.Resolve(pPath)
         If me._session.Capabilities().SupportsFileSize Then
            FileSize = me._session.Engine().FileSize(fullPath)
            Exit Function
         End If
         Dim found As FtpItem = me._listing.Find(fullPath)
         If Not Assigned(found) Then
            Throw New FtpException(FtpErrorKind.NotFound(), "FileSize", fullPath, FtpErrors.RemoteNotFound(fullPath))
         End If
         FileSize = found.Size
         found.Free()
      End Function

      Private Sub RequirePath(pPath As String, pOperation As String)
         If Trim(pPath) = "" Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), pOperation, "", FtpErrors.PathRequired())
         End If
      End Sub

      Overrides Sub Dispose()
         me._session = Null
         me._listing = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
