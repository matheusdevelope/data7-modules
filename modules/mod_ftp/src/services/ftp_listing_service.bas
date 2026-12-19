Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_exception
Imports ftp_int64
Imports ftp_path
Imports ftp_error_info
Imports ftp_item
Imports ftp_item_list
Imports ftp_list_options
Imports ftp_session

Namespace ftp_listing_service

   ' Remote listings and lookups. Returned lists and items are owned by the caller.
   ' Item FullPath values are always absolute ("/a/b.txt"); "." and ".." entries are dropped.
   Class FtpListingService
      Inherits TTObject

      Private _session As FtpSession

      Sub New(pSession As FtpSession)
         MyBase.New()
         me._session = pSession
      End Sub

      ' Absolute remote path; relative paths are resolved against the current remote directory.
      Function Resolve(pPath As String) As String
         Dim target As String = FtpPath.Normalize(pPath)
         If FtpPath.IsAbsolute(target) Then
            Resolve = target
            Exit Function
         End If
         Dim current As String = FtpPath.Normalize(me._session.Engine().CurrentDirectory())
         If current = "" Then
            current = "/"
         End If
         If (target = "") Or (target = ".") Then
            Resolve = current
         Else
            Resolve = FtpPath.Combine(current, target)
         End If
      End Function

      ' Direct children of pPath whose names match pPattern (files and directories).
      Function ListDirectory(pPath As String, pPattern As String) As FtpItemList
         me._session.EnsureConnected("List")
         Dim folder As String = me.Resolve(pPath)
         Dim raw As FtpItemList = me._session.Engine().ListDirectory(folder, "*")
         Dim result As New FtpItemList()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To raw.Count() - 1
            entry = raw.ItemAt(i)
            If me.IsRealEntry(entry.Name) And FtpPath.MatchesPattern(entry.Name, pPattern) Then
               result.Add(me.Rebase(entry, folder))
            End If
         Next
         raw.Free()
         ListDirectory = result
      End Function

      ' Filtered (optionally recursive) listing. pOptions may be Null (defaults).
      Function Search(pPath As String, pOptions As FtpListOptions) As FtpItemList
         me._session.EnsureConnected("List")
         Dim options As New FtpListOptions(pOptions)
         Dim result As New FtpItemList()
         me.Walk(me.Resolve(pPath), options, 0, result)
         options.Free()
         Search = result
      End Function

      ' Clone of the item at pPath, or Null when it does not exist. The root is reported as a directory.
      Function Find(pPath As String) As FtpItem
         me._session.EnsureConnected("Find")
         Dim fullPath As String = me.Resolve(pPath)
         If fullPath = "/" Then
            Find = New FtpItem("", "/", FtpItemKind.Directory(), FtpInt64.Zero())
            Exit Function
         End If
         Dim parentPath As String = FtpPath.ParentOf(fullPath)
         Dim itemName As String = FtpPath.NameOf(fullPath)
         Dim raw As FtpItemList = Null
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Try
            raw = me._session.Engine().ListDirectory(parentPath, "*")
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            If errFtp And errKind.IsValue(FtpErrorKind.NotFound()) Then
               raw = Null
            ElseIf errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         If Not Assigned(raw) Then
            Find = Null
            Exit Function
         End If
         Dim hit As FtpItem = raw.FindByName(itemName)
         If Assigned(hit) Then
            Find = me.Rebase(hit, parentPath)
         Else
            Find = Null
         End If
         raw.Free()
      End Function

      Function Exists(pPath As String) As Boolean
         Dim found As FtpItem = me.Find(pPath)
         Exists = Assigned(found)
         If Assigned(found) Then
            found.Free()
         End If
      End Function

      Function FileExists(pPath As String) As Boolean
         Dim found As FtpItem = me.Find(pPath)
         FileExists = False
         If Assigned(found) Then
            FileExists = found.IsFile()
            found.Free()
         End If
      End Function

      Function DirectoryExists(pPath As String) As Boolean
         Dim found As FtpItem = me.Find(pPath)
         DirectoryExists = False
         If Assigned(found) Then
            DirectoryExists = found.IsDirectory()
            found.Free()
         End If
      End Function

      Private Sub Walk(pFolder As String, pOptions As FtpListOptions, pDepth As Integer, pResult As FtpItemList)
         Dim raw As FtpItemList = me._session.Engine().ListDirectory(pFolder, "*")
         Dim children As New StringList()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To raw.Count() - 1
            entry = raw.ItemAt(i)
            If me.IsRealEntry(entry.Name) Then
               If entry.IsDirectory() Then
                  If pOptions.IncludeDirectories Then
                     pResult.Add(me.Rebase(entry, pFolder))
                  End If
                  children.Add(FtpPath.Combine(pFolder, entry.Name))
               ElseIf pOptions.IncludeFiles And FtpPath.MatchesPattern(entry.Name, pOptions.Pattern) Then
                  pResult.Add(me.Rebase(entry, pFolder))
               End If
            End If
         Next
         raw.Free()
         If pOptions.Recursive And ((pOptions.MaxDepth < 0) Or (pDepth < pOptions.MaxDepth)) Then
            For i = 0 To children.Count - 1
               me.Walk(children.Strings(i), pOptions, pDepth + 1, pResult)
            Next
         End If
         children.Free()
      End Sub

      Private Function IsRealEntry(pName As String) As Boolean
         IsRealEntry = (pName <> "") And (pName <> ".") And (pName <> "..")
      End Function

      Private Function Rebase(pEntry As FtpItem, pFolder As String) As FtpItem
         Dim copy As FtpItem = pEntry.Clone()
         copy.FullPath = FtpPath.Combine(pFolder, pEntry.Name)
         Rebase = copy
      End Function

      Overrides Sub Dispose()
         me._session = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
