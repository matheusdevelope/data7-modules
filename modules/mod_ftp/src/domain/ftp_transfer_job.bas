Imports mod_tobject

Namespace ftp_transfer_job

   ' One file of a folder transfer plan.
   Class FtpTransferJob
      Inherits TTObject

      LocalPath As String
      RemotePath As String
      Size As Int64

      Sub New(pLocalPath As String, pRemotePath As String, pSize As Int64)
         MyBase.New()
         me.LocalPath = pLocalPath
         me.RemotePath = pRemotePath
         me.Size = pSize
      End Sub

      Overrides Function GetID() As String
         GetID = me.LocalPath & "|" & me.RemotePath
      End Function

      Overrides Function ToString() As String
         ToString = me.LocalPath & " <-> " & me.RemotePath & " (" & me.Size.ToString() & ")"
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
