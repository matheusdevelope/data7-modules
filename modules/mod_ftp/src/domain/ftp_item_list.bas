Imports mod_tobject
Imports mod_tlist
Imports ftp_int64
Imports ftp_item

Namespace ftp_item_list

   ' Owned list of FtpItem. Filtering helpers return new lists with cloned items.
   Class FtpItemList
      Inherits TTObject

      Private _items As TTList<FtpItem>

      Sub New()
         MyBase.New()
         me._items = New TTList<FtpItem>()
      End Sub

      Sub Add(pItem As FtpItem)
         If Assigned(pItem) Then
            me._items.Push(pItem)
         End If
      End Sub

      Function Count() As Integer
         Count = me._items.Length
      End Function

      Function ItemAt(pIndex As Integer) As FtpItem
         ItemAt = me._items.Take(pIndex)
      End Function

      Function FindByName(pName As String) As FtpItem
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To me._items.Length - 1
            entry = me._items.Take(i)
            If entry.Name = pName Then
               FindByName = entry
               Exit Function
            End If
         Next
         FindByName = Null
      End Function

      Function ContainsName(pName As String) As Boolean
         ContainsName = Assigned(me.FindByName(pName))
      End Function

      Function Files() As FtpItemList
         Dim result As New FtpItemList()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To me._items.Length - 1
            entry = me._items.Take(i)
            If entry.IsFile() Then
               result.Add(entry.Clone())
            End If
         Next
         Files = result
      End Function

      Function Directories() As FtpItemList
         Dim result As New FtpItemList()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To me._items.Length - 1
            entry = me._items.Take(i)
            If entry.IsDirectory() Then
               result.Add(entry.Clone())
            End If
         Next
         Directories = result
      End Function

      ' Sum of file sizes.
      Function TotalSize() As Int64
         Dim total As Int64 = FtpInt64.Zero()
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To me._items.Length - 1
            entry = me._items.Take(i)
            If entry.IsFile() Then
               total = total + entry.Size
            End If
         Next
         TotalSize = total
      End Function

      Sub Clear()
         me._items.Clean()
      End Sub

      Overrides Function ToString() As String
         Dim lines As String = "FtpItemList(" & CStr(me._items.Length) & ")"
         Dim i As Integer
         Dim entry As FtpItem
         For i = 0 To me._items.Length - 1
            entry = me._items.Take(i)
            lines = lines & Char(13) & Char(10) & "  " & entry.Kind.AsString & "  " & entry.FullPath & "  " & entry.Size.ToString()
         Next
         ToString = lines
      End Function

      Overrides Sub Dispose()
         If Assigned(me._items) Then
            me._items.Free()
            me._items = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
