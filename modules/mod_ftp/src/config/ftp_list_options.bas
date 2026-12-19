Imports mod_tobject

Namespace ftp_list_options

   Class FtpListOptions
      Inherits TTObject

      ' Wildcard applied to file names ("*", "*.zip", "backup_??.sql"). Directories are always walked.
      Pattern As String
      IncludeFiles As Boolean
      IncludeDirectories As Boolean
      Recursive As Boolean
      ' -1 = unlimited; 0 = only the given directory.
      MaxDepth As Integer

      Sub New()
         MyBase.New()
         me.Defaults()
      End Sub

      Sub New(pPattern As String, pRecursive As Boolean)
         MyBase.New()
         me.Defaults()
         me.Pattern = pPattern
         me.Recursive = pRecursive
      End Sub

      ' Copy constructor; pValue = Null gives the defaults.
      Sub New(pValue As FtpListOptions)
         MyBase.New()
         me.Defaults()
         me.Assign(pValue)
      End Sub

      Sub Defaults()
         me.Pattern = "*"
         me.IncludeFiles = True
         me.IncludeDirectories = True
         me.Recursive = False
         me.MaxDepth = -1
      End Sub

      Sub Assign(pValue As FtpListOptions)
         If Assigned(pValue) Then
            me.Pattern = pValue.Pattern
            me.IncludeFiles = pValue.IncludeFiles
            me.IncludeDirectories = pValue.IncludeDirectories
            me.Recursive = pValue.Recursive
            me.MaxDepth = pValue.MaxDepth
         End If
      End Sub

      Overrides Function Clone() As FtpListOptions
         Clone = New FtpListOptions(me)
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
