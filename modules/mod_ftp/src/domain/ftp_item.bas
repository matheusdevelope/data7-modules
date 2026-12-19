Imports mod_tobject
Imports ftp_enums
Imports ftp_int64

Namespace ftp_item

   ' Remote file or directory entry, independent of the engine that listed it.
   Class FtpItem
      Inherits TTObject

      Name As String
      FullPath As String
      Kind As FtpItemKind
      Size As Int64
      ModifiedAt As TDateTime
      HasModifiedAt As Boolean
      ' Optional engine-specific raw description (diagnostics only).
      RawInfo As String

      Sub New()
         MyBase.New()
         me.Name = ""
         me.FullPath = ""
         me.Kind = FtpItemKind.File()
         me.Size = FtpInt64.Zero()
         me.ModifiedAt = 0
         me.HasModifiedAt = False
         me.RawInfo = ""
      End Sub

      Sub New(pName As String, pFullPath As String, pKind As FtpItemKind, pSize As Int64)
         MyBase.New()
         me.Name = pName
         me.FullPath = pFullPath
         me.Kind = pKind
         me.Size = pSize
         me.ModifiedAt = 0
         me.HasModifiedAt = False
         me.RawInfo = ""
      End Sub

      Sub New(pValue As FtpItem)
         MyBase.New()
         me.Assign(pValue)
      End Sub

      Sub Assign(pValue As FtpItem)
         If Assigned(pValue) Then
            me.Name = pValue.Name
            me.FullPath = pValue.FullPath
            me.Kind = pValue.Kind
            me.Size = pValue.Size
            me.ModifiedAt = pValue.ModifiedAt
            me.HasModifiedAt = pValue.HasModifiedAt
            me.RawInfo = pValue.RawInfo
         End If
      End Sub

      Overrides Function Clone() As FtpItem
         Clone = New FtpItem(me)
      End Function

      Function IsFile() As Boolean
         IsFile = me.Kind.IsValue(FtpItemKind.File())
      End Function

      Function IsDirectory() As Boolean
         IsDirectory = me.Kind.IsValue(FtpItemKind.Directory())
      End Function

      Overrides Function GetID() As String
         GetID = me.FullPath
      End Function

      Overrides Function ToString() As String
         With me.BuildLogger("FtpItem")
            .PropStr("Name", me.Name)
            .PropStr("FullPath", me.FullPath)
            .PropStr("Kind", me.Kind.AsString)
            .PropStr("Size", me.Size.ToString())
            If me.HasModifiedAt Then
               .PropStr("ModifiedAt", me.ModifiedAt.ToString("yyyy-mm-dd hh:nn:ss"))
            End If
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
         me.Kind = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
