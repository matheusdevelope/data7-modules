Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_path
Imports ftp_item
Imports ftp_item_list
Imports ftp_session
Imports ftp_listing_service

Namespace ftp_directory_service

   ' Remote directory operations (current directory, create with parents, remove recursively).
   Class FtpDirectoryService
      Inherits TTObject

      Private _session As FtpSession
      Private _listing As FtpListingService

      Sub New(pSession As FtpSession, pListing As FtpListingService)
         MyBase.New()
         me._session = pSession
         me._listing = pListing
      End Sub

      Function CurrentDirectory() As String
         me._session.EnsureConnected("CurrentDirectory")
         CurrentDirectory = me._session.Engine().CurrentDirectory()
      End Function

      Sub ChangeDirectory(pPath As String)
         me._session.EnsureConnected("ChangeDirectory")
         me.RequirePath(pPath, "ChangeDirectory")
         me._session.Engine().ChangeDirectory(me._listing.Resolve(pPath))
      End Sub

      Function Exists(pPath As String) As Boolean
         Exists = me._listing.DirectoryExists(pPath)
      End Function

      ' Creates a single directory (the parent must exist).
      Sub MakeDirectory(pPath As String)
         me._session.EnsureConnected("MakeDirectory")
         me.RequirePath(pPath, "MakeDirectory")
         me.RequireCapability(me._session.Capabilities().SupportsMakeDirectory, "MakeDirectory")
         me._session.Engine().MakeDirectory(me._listing.Resolve(pPath))
      End Sub

      ' Creates pPath and every missing parent. Returns how many directories were created.
      Function MakeDirectories(pPath As String) As Integer
         me._session.EnsureConnected("MakeDirectory")
         me.RequirePath(pPath, "MakeDirectory")
         me.RequireCapability(me._session.Capabilities().SupportsMakeDirectory, "MakeDirectory")
         Dim fullPath As String = me._listing.Resolve(pPath)
         Dim parts As StringList = FtpPath.Segments(fullPath)
         Dim current As String = "/"
         Dim created As Integer = 0
         Dim creating As Boolean = False
         Dim i As Integer
         For i = 0 To parts.Count - 1
            current = FtpPath.Combine(current, parts.Strings(i))
            If Not creating Then
               creating = Not me._listing.DirectoryExists(current)
            End If
            If creating Then
               me._session.Engine().MakeDirectory(current)
               created = created + 1
            End If
         Next
         parts.Free()
         MakeDirectories = created
      End Function

      ' Removes an empty directory.
      Sub RemoveDirectory(pPath As String)
         me._session.EnsureConnected("RemoveDirectory")
         me.RequirePath(pPath, "RemoveDirectory")
         me.RequireCapability(me._session.Capabilities().SupportsRemoveDirectory, "RemoveDirectory")
         me._session.Engine().RemoveDirectory(me._listing.Resolve(pPath))
      End Sub

      ' Removes a directory with all its files and subdirectories.
      Sub RemoveTree(pPath As String)
         me._session.EnsureConnected("RemoveDirectory")
         me.RequirePath(pPath, "RemoveDirectory")
         me.RequireCapability(me._session.Capabilities().SupportsRemoveDirectory, "RemoveDirectory")
         Dim fullPath As String = me._listing.Resolve(pPath)
         If fullPath = "/" Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "RemoveDirectory", fullPath, FtpErrors.PathRequired())
         End If
         me.RemoveTreeAt(fullPath)
      End Sub

      Private Sub RemoveTreeAt(pFullPath As String)
         Dim entries As FtpItemList = me._listing.ListDirectory(pFullPath, "*")
         Dim subfolders As New StringList()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To entries.Count() - 1
            entry = entries.ItemAt(i)
            If entry.IsDirectory() Then
               subfolders.Add(entry.FullPath)
            Else
               me._session.Engine().DeleteFile(entry.FullPath)
            End If
         Next
         entries.Free()
         For i = 0 To subfolders.Count - 1
            me.RemoveTreeAt(subfolders.Strings(i))
         Next
         subfolders.Free()
         me._session.Engine().RemoveDirectory(pFullPath)
      End Sub

      Private Sub RequirePath(pPath As String, pOperation As String)
         If Trim(pPath) = "" Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), pOperation, "", FtpErrors.PathRequired())
         End If
      End Sub

      Private Sub RequireCapability(pSupported As Boolean, pOperation As String)
         If Not pSupported Then
            Throw New FtpException(FtpErrorKind.NotSupported(), pOperation, "", FtpErrors.NotSupported(pOperation, me._session.EngineName()))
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
