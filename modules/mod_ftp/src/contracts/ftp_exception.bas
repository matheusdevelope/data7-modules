Imports ftp_enums

' Engine-neutral FTP error. Consumers branch on Kind, never on native codes.
Namespace ftp_exception

   Class FtpException
      Inherits Exception

      Kind As FtpErrorKind
      Operation As String
      RemotePath As String
      Detail As String
      NativeCode As String
      ServerResponse As String

      Sub New(pKind As FtpErrorKind, pOperation As String, pRemotePath As String, pDetail As String, pNativeCode As String = "", pServerResponse As String = "")
         ' data7:disable-next-line unknown-member
         MyBase.New(FtpException.Compose(pKind, pOperation, pRemotePath, pDetail, pServerResponse))
         me.Kind = pKind
         me.Operation = pOperation
         me.RemotePath = pRemotePath
         me.Detail = pDetail
         me.NativeCode = pNativeCode
         me.ServerResponse = pServerResponse
      End Sub

      Shared Function Compose(pKind As FtpErrorKind, pOperation As String, pRemotePath As String, pDetail As String, pServerResponse As String) As String
         Dim text As String = "FTP " & pOperation & " failed [" & pKind.AsString & "]"
         If pRemotePath <> "" Then
            text = text & " " & pRemotePath
         End If
         If pDetail <> "" Then
            text = text & ": " & pDetail
         End If
         If Trim(pServerResponse) <> "" Then
            text = text & " (server: " & Trim(pServerResponse) & ")"
         End If
         Compose = text
      End Function

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
