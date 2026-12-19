Imports Collections
Imports mod_tobject
Imports mod_tlist
Imports ftp_buffer

Namespace ftp_memory_store

   ' One in-memory file. Deleted entries stay in the list with Live = False and are reused.
   Class FtpMemoryEntry
      Inherits TTObject

      Path As String
      Key As String
      Live As Boolean
      Data As FtpBuffer

      Sub New(pPath As String, pKey As String)
         MyBase.New()
         me.Path = pPath
         me.Key = pKey
         me.Live = True
         me.Data = New FtpBuffer(256)
      End Sub

      Overrides Function GetID() As String
         GetID = me.Key
      End Function

      Overrides Sub Dispose()
         If Assigned(me.Data) Then
            me.Data.Free()
            me.Data = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Files and folders kept in memory (test doubles for the local disk and for a remote server).
   ' Paths arrive already normalized by the caller.
   Class FtpMemoryStore
      Inherits TTObject

      Private _entries As TTList<FtpMemoryEntry>
      Private _folders As StringList
      Private _ignoreCase As Boolean

      Sub New(pIgnoreCase As Boolean)
         MyBase.New()
         me._entries = New TTList<FtpMemoryEntry>()
         me._folders = New StringList()
         me._ignoreCase = pIgnoreCase
      End Sub

      Function KeyOf(pPath As String) As String
         If me._ignoreCase Then
            KeyOf = LCase(pPath)
         Else
            KeyOf = pPath
         End If
      End Function

      Function FindFile(pPath As String) As FtpMemoryEntry
         Dim wanted As String = me.KeyOf(pPath)
         Dim i As Integer
         Dim entry As FtpMemoryEntry
         For i = 0 To me._entries.Length - 1
            entry = me._entries.Take(i)
            If entry.Live And (entry.Key = wanted) Then
               FindFile = entry
               Exit Function
            End If
         Next
         FindFile = Null
      End Function

      ' Creates or truncates the file.
      Function PutFile(pPath As String) As FtpMemoryEntry
         Dim entry As FtpMemoryEntry = me.FindFile(pPath)
         Dim i As Integer
         If Not Assigned(entry) Then
            For i = 0 To me._entries.Length - 1
               If Not me._entries.Take(i).Live Then
                  entry = me._entries.Take(i)
                  Exit For
               End If
            Next
         End If
         If Not Assigned(entry) Then
            entry = New FtpMemoryEntry(pPath, me.KeyOf(pPath))
            me._entries.Push(entry)
         End If
         entry.Path = pPath
         entry.Key = me.KeyOf(pPath)
         entry.Live = True
         entry.Data.Clear()
         PutFile = entry
      End Function

      ' Existing file (kept as is) or a new empty one.
      Function OpenOrPutFile(pPath As String) As FtpMemoryEntry
         Dim entry As FtpMemoryEntry = me.FindFile(pPath)
         If Not Assigned(entry) Then
            entry = me.PutFile(pPath)
         End If
         OpenOrPutFile = entry
      End Function

      Sub RemoveFile(pPath As String)
         Dim entry As FtpMemoryEntry = me.FindFile(pPath)
         If Assigned(entry) Then
            entry.Live = False
            entry.Data.Clear()
         End If
      End Sub

      ' Includes dead entries; check Live.
      Function EntryCount() As Integer
         EntryCount = me._entries.Length
      End Function

      Function EntryAt(pIndex As Integer) As FtpMemoryEntry
         EntryAt = me._entries.Take(pIndex)
      End Function

      Function LiveFileCount() As Integer
         Dim total As Integer = 0
         Dim i As Integer
         For i = 0 To me._entries.Length - 1
            If me._entries.Take(i).Live Then
               total = total + 1
            End If
         Next
         LiveFileCount = total
      End Function

      Function FolderIndex(pPath As String) As Integer
         Dim wanted As String = me.KeyOf(pPath)
         Dim i As Integer
         For i = 0 To me._folders.Count - 1
            If me.KeyOf(me._folders.Strings(i)) = wanted Then
               FolderIndex = i
               Exit Function
            End If
         Next
         FolderIndex = -1
      End Function

      Function HasFolder(pPath As String) As Boolean
         HasFolder = (me.FolderIndex(pPath) >= 0)
      End Function

      Sub AddFolder(pPath As String)
         If Not me.HasFolder(pPath) Then
            me._folders.Add(pPath)
         End If
      End Sub

      Sub RemoveFolder(pPath As String)
         Dim idx As Integer = me.FolderIndex(pPath)
         If idx >= 0 Then
            me._folders.Delete(idx)
         End If
      End Sub

      Function FolderCount() As Integer
         FolderCount = me._folders.Count
      End Function

      Function FolderAt(pIndex As Integer) As String
         FolderAt = me._folders.Strings(pIndex)
      End Function

      Overrides Sub Dispose()
         If Assigned(me._entries) Then
            me._entries.Free()
            me._entries = Null
         End If
         If Assigned(me._folders) Then
            me._folders.Free()
            me._folders = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
