Imports Collections
Imports ftp_enums
Imports ftp_exception
Imports ftp_int64
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_memory_streams
Imports ftp_local_file_system
Imports ftp_memory_store

Namespace ftp_memory_local_file_system

   ' Case-insensitive in-memory local disk for core tests (paths like "M:\work\a.txt").
   Class FtpMemoryLocalFileSystem
      Inherits FtpLocalFileSystem

      Private _store As FtpMemoryStore

      Sub New()
         MyBase.New()
         me._store = New FtpMemoryStore(True)
      End Sub

      Overrides Function FileExists(pPath As String) As Boolean
         FileExists = Assigned(me._store.FindFile(me.NormalizePath(pPath)))
      End Function

      Overrides Function DirectoryExists(pPath As String) As Boolean
         DirectoryExists = me._store.HasFolder(me.NormalizePath(pPath))
      End Function

      Overrides Sub EnsureDirectory(pPath As String)
         Dim current As String = me.NormalizePath(pPath)
         While (current <> "") And (Not me._store.HasFolder(current))
            me._store.AddFolder(current)
            If me.ParentOf(current) = current Then
               current = ""
            Else
               current = me.ParentOf(current)
            End If
         End While
      End Sub

      Overrides Sub DeleteFile(pPath As String)
         me._store.RemoveFile(me.NormalizePath(pPath))
      End Sub

      Overrides Function FileSize(pPath As String) As Int64
         FileSize = FtpInt64.FromLong(me.Require(pPath, "FileSize").Data.Length)
      End Function

      Overrides Function OpenRead(pPath As String) As FtpByteSource
         OpenRead = New FtpMemorySource(me.Require(pPath, "OpenRead").Data, False)
      End Function

      Overrides Function OpenWrite(pPath As String) As FtpByteSink
         Dim target As String = me.NormalizePath(pPath)
         Dim parentPath As String = me.ParentOf(target)
         If (parentPath <> "") And (Not me._store.HasFolder(parentPath)) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenWrite", "", "Local folder not found: " & parentPath)
         End If
         OpenWrite = New FtpMemorySink(me._store.PutFile(target).Data)
      End Function

      Overrides Function OpenReadFrom(pPath As String, pOffset As Int64) As FtpByteSource
         Dim reader As New FtpMemorySource(me.Require(pPath, "OpenReadFrom").Data, False)
         reader.SkipTo(FtpInt64.ToLong(pOffset))
         OpenReadFrom = reader
      End Function

      Overrides Function OpenAppend(pPath As String) As FtpByteSink
         Dim target As String = me.NormalizePath(pPath)
         Dim parentPath As String = me.ParentOf(target)
         If (parentPath <> "") And (Not me._store.HasFolder(parentPath)) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenAppend", "", "Local folder not found: " & parentPath)
         End If
         OpenAppend = New FtpMemorySink(me._store.OpenOrPutFile(target).Data)
      End Function

      Overrides Function ListFiles(pRoot As String, pRecursive As Boolean) As StringList
         Dim result As New StringList()
         Dim i As Integer
         Dim entry As FtpMemoryEntry
         Dim relative As String
         For i = 0 To me._store.EntryCount() - 1
            entry = me._store.EntryAt(i)
            If entry.Live Then
               relative = me.RelativePath(pRoot, entry.Path)
               If (relative <> "") And (pRecursive Or (InStr(relative, "\") = 0)) Then
                  result.Add(entry.Path)
               End If
            End If
         Next
         ListFiles = result
      End Function

      Overrides Function ListDirectories(pRoot As String, pRecursive As Boolean) As StringList
         Dim result As New StringList()
         Dim i As Integer
         Dim folder As String
         Dim relative As String
         For i = 0 To me._store.FolderCount() - 1
            folder = me._store.FolderAt(i)
            relative = me.RelativePath(pRoot, folder)
            If (relative <> "") And (pRecursive Or (InStr(relative, "\") = 0)) Then
               result.Add(folder)
            End If
         Next
         ListDirectories = result
      End Function

      ' ---- test helpers -------------------------------------------------------------------

      Sub WriteText(pPath As String, pText As String)
         Dim target As String = me.NormalizePath(pPath)
         me.EnsureDirectory(me.ParentOf(target))
         Dim entry As FtpMemoryEntry = me._store.PutFile(target)
         entry.Data.WriteText(0, pText, FtpBuffer.Utf8CodePage())
      End Sub

      ' Copies pData into the file (the caller keeps pData).
      Sub WriteBytes(pPath As String, pData As FtpBuffer)
         Dim target As String = me.NormalizePath(pPath)
         me.EnsureDirectory(me.ParentOf(target))
         me._store.PutFile(target).Data.Append(pData, pData.Length)
      End Sub

      Function ReadText(pPath As String) As String
         ReadText = me.Require(pPath, "ReadText").Data.ToText(FtpBuffer.Utf8CodePage())
      End Function

      ' Owned by the file system.
      Function ReadBuffer(pPath As String) As FtpBuffer
         ReadBuffer = me.Require(pPath, "ReadBuffer").Data
      End Function

      Function FileCount() As Integer
         FileCount = me._store.LiveFileCount()
      End Function

      Private Function Require(pPath As String, pOperation As String) As FtpMemoryEntry
         Dim entry As FtpMemoryEntry = me._store.FindFile(me.NormalizePath(pPath))
         If Not Assigned(entry) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), pOperation, "", "Local file not found: " & pPath)
         End If
         Require = entry
      End Function

      Overrides Sub Dispose()
         If Assigned(me._store) Then
            me._store.Free()
            me._store = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
