Imports Collections
Imports TFile
Imports TDirectory
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_int64
Imports ftp_byte_stream
Imports ftp_kernel32_api
Imports ftp_local_streams
Imports ftp_local_file_system

Namespace ftp_win32_local_file_system

   ' Production local file system: mod_io for directories, Win32 handles for binary streams.
   Class FtpWin32LocalFileSystem
      Inherits FtpLocalFileSystem

      Sub New()
         MyBase.New()
      End Sub

      Overrides Function FileExists(pPath As String) As Boolean
         FileExists = TFile.Exists(pPath)
      End Function

      Overrides Function DirectoryExists(pPath As String) As Boolean
         DirectoryExists = TDirectory.Exists(pPath)
      End Function

      Overrides Sub EnsureDirectory(pPath As String)
         Dim folder As String = me.NormalizePath(pPath)
         If folder = "" Then
            Exit Sub
         End If
         If Not TDirectory.Exists(folder) Then
            TDirectory.EnsureDirectory(folder)
         End If
         If Not TDirectory.Exists(folder) Then
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "EnsureLocalDirectory", "", FtpErrors.LocalWriteFailed(folder))
         End If
      End Sub

      Overrides Sub DeleteFile(pPath As String)
         If Not TFile.Exists(pPath) Then
            Exit Sub
         End If
         If Not FtpKernel32.DeleteFile(pPath) Then
            Dim code As Long = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "DeleteLocal", "", FtpErrors.LocalWriteFailed(pPath), CStr(code))
         End If
      End Sub

      Overrides Function FileSize(pPath As String) As Int64
         Dim handle As Long = FtpKernel32.OpenFileRead(pPath)
         If handle = FtpKernel32.InvalidHandle() Then
            Dim code As Long = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "LocalFileSize", "", FtpErrors.LocalFileNotFound(pPath), CStr(code))
         End If
         Dim high As Long = 0
         Dim low As Long = FtpKernel32.FileSizeParts(handle, high)
         FtpKernel32.CloseFile(handle)
         FileSize = FtpInt64.FromParts(high, low)
      End Function

      Overrides Function OpenRead(pPath As String) As FtpByteSource
         Dim handle As Long = FtpKernel32.OpenFileRead(pPath)
         If handle = FtpKernel32.InvalidHandle() Then
            Dim code As Long = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalRead", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
         End If
         OpenRead = New FtpLocalFileSource(handle, pPath)
      End Function

      Overrides Function OpenWrite(pPath As String) As FtpByteSink
         Dim handle As Long = FtpKernel32.OpenFileWrite(pPath)
         If handle = FtpKernel32.InvalidHandle() Then
            Dim code As Long = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalWrite", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
         End If
         OpenWrite = New FtpLocalFileSink(handle, pPath)
      End Function

      Overrides Function OpenReadFrom(pPath As String, pOffset As Int64) As FtpByteSource
         Dim handle As Long = FtpKernel32.OpenFileRead(pPath)
         Dim code As Long = 0
         If handle = FtpKernel32.InvalidHandle() Then
            code = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalRead", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
         End If
         If pOffset > 0 Then
            If Not FtpKernel32.SeekFile(handle, FtpInt64.HighPart(pOffset), FtpInt64.LowPart(pOffset)) Then
               code = FtpKernel32.LastError()
               FtpKernel32.CloseFile(handle)
               Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalRead", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
            End If
         End If
         OpenReadFrom = New FtpLocalFileSource(handle, pPath)
      End Function

      Overrides Function OpenAppend(pPath As String) As FtpByteSink
         Dim handle As Long = FtpKernel32.OpenFileAppend(pPath)
         Dim code As Long = 0
         If handle = FtpKernel32.InvalidHandle() Then
            code = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalAppend", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
         End If
         If Not FtpKernel32.SeekFileEnd(handle) Then
            code = FtpKernel32.LastError()
            FtpKernel32.CloseFile(handle)
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "OpenLocalAppend", "", FtpErrors.LocalOpenFailed(pPath), CStr(code))
         End If
         OpenAppend = New FtpLocalFileSink(handle, pPath)
      End Function

      Overrides Function ListFiles(pRoot As String, pRecursive As Boolean) As StringList
         Dim found As New StringList()
         Dim root As String = me.NormalizePath(pRoot)
         If (root = "") Or (Not TDirectory.Exists(root)) Then
            ListFiles = found
            Exit Function
         End If
         me._CollectEntries(root, True, False, pRecursive, found)
         ListFiles = found
      End Function

      Overrides Function ListDirectories(pRoot As String, pRecursive As Boolean) As StringList
         Dim found As New StringList()
         Dim root As String = me.NormalizePath(pRoot)
         If (root = "") Or (Not TDirectory.Exists(root)) Then
            ListDirectories = found
            Exit Function
         End If
         me._CollectEntries(root, False, True, pRecursive, found)
         ListDirectories = found
      End Function

      Private Sub _CollectEntries(pFolder As String, pWantFiles As Boolean, pWantDirs As Boolean, pRecursive As Boolean, pOut As StringList)
         Dim subDirs As New StringList()
         Dim buf As Long = FtpKernel32.Alloc(FtpKernel32.DirFindSize())
         Dim pattern As String = pFolder & "\*"
         Dim handle As Long = FtpKernel32.OpenDirFind(pattern, buf)
         Dim more As Boolean = False
         Dim entryName As String = ""
         Dim fullPath As String = ""
         Dim isDir As Boolean = False
         Dim idx As Integer = 0
         If handle <> FtpKernel32.InvalidHandle() Then
            more = True
            While more
               entryName = FtpKernel32.DirFindName(buf)
               If (entryName <> "") And (entryName <> ".") And (entryName <> "..") Then
                  fullPath = me.Combine(pFolder, entryName)
                  isDir = FtpKernel32.DirFindIsFolder(buf)
                  If isDir Then
                     If pWantDirs Then
                        pOut.Add(fullPath)
                     End If
                     If pRecursive Then
                        subDirs.Add(fullPath)
                     End If
                  Else
                     If pWantFiles Then
                        pOut.Add(fullPath)
                     End If
                  End If
               End If
               more = FtpKernel32.NextDirFind(handle, buf)
            End While
            FtpKernel32.CloseDirFind(handle)
         End If
         FtpKernel32.Release(buf)
         For idx = 0 To subDirs.Count - 1
            me._CollectEntries(subDirs.Strings(idx), pWantFiles, pWantDirs, True, pOut)
         Next
         subDirs.Free()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
