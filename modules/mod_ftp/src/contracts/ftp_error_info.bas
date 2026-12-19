Imports mod_tobject
Imports ftp_enums
Imports ftp_exception

' Classifies caught exceptions without casting them.
' Runtime constraints:
'  - Test the type with TypeOf(ex) Is FtpException, never by comparing ClassName() with a string:
'    uglified builds rename classes, so the string no longer matches.
'  - Helpers that accept Exception take it as their ONLY parameter and never forward it to another function.
'  - Never cast an exception inside a helper; cast only at the Catch site when needed.
'  - Never re-throw a caught Exception instance ("Throw ex") across cleanup blocks: capture its Message
'    and type (TypeOf) at the Catch site and throw a new FtpException reconstructed from the text.
Namespace ftp_error_info

   Class FtpErrorInfo
      Inherits TTObject

      Shared Function IsFtpException(pEx As Exception) As Boolean
         If pEx = Null Then
            IsFtpException = False
            Exit Function
         End If
         IsFtpException = (TypeOf(pEx) Is FtpException)
      End Function

      Shared Function MessageOf(pEx As Exception) As String
         If pEx = Null Then
            MessageOf = ""
            Exit Function
         End If
         Dim text As String = pEx.Message
         MessageOf = text
      End Function

      ' Kind name written by FtpException ("" when absent or non-FTP).
      Shared Function KindNameOf(pEx As Exception) As String
         If pEx = Null Then
            KindNameOf = ""
            Exit Function
         End If
         If Not (TypeOf(pEx) Is FtpException) Then
            KindNameOf = ""
            Exit Function
         End If
         Dim text As String = pEx.Message
         KindNameOf = FtpErrorInfo.KindNameFromText(text)
      End Function

      ' Kind of any exception; non-FTP exceptions map to Unknown.
      Shared Function KindOf(pEx As Exception) As FtpErrorKind
         If pEx = Null Then
            KindOf = FtpErrorKind.Unknown()
            Exit Function
         End If
         If Not (TypeOf(pEx) Is FtpException) Then
            KindOf = FtpErrorKind.Unknown()
            Exit Function
         End If
         Dim text As String = pEx.Message
         KindOf = FtpErrorInfo.KindFromName(FtpErrorInfo.KindNameFromText(text))
      End Function

      ' ---- pure text parsers (used when re-raising after cleanup) --------------------------

      Shared Function KindNameFromText(pText As String) As String
         Dim found As String = ""
         Dim marker As Integer = InStr(pText, " failed [")
         If marker > 0 Then
            Dim rest As String = Mid(pText, marker + 9, Len(pText))
            Dim finish As Integer = InStr(rest, "]")
            If finish > 1 Then
               found = Left(rest, finish - 1)
            End If
         End If
         KindNameFromText = found
      End Function

      Shared Function KindFromText(pText As String) As FtpErrorKind
         KindFromText = FtpErrorInfo.KindFromName(FtpErrorInfo.KindNameFromText(pText))
      End Function

      Shared Function OperationFromText(pText As String) As String
         Dim marker As Integer = InStr(pText, " failed [")
         If (marker > 5) And (Left(pText, 4) = "FTP ") Then
            OperationFromText = Mid(pText, 5, marker - 5)
         Else
            OperationFromText = "FTP"
         End If
      End Function

      Shared Function PathFromText(pText As String) As String
         Dim tail As String = FtpErrorInfo.TailAfterKind(pText)
         If (Left(tail, 1) = " ") And (Left(tail, 2) <> ": ") Then
            Dim colonAt As Integer = InStr(tail, ": ")
            If colonAt > 1 Then
               PathFromText = Mid(tail, 2, colonAt - 2)
            Else
               PathFromText = Mid(tail, 2, Len(tail))
            End If
         Else
            PathFromText = ""
         End If
      End Function

      Shared Function DetailFromText(pText As String) As String
         Dim tail As String = FtpErrorInfo.TailAfterKind(pText)
         If Left(tail, 2) = ": " Then
            DetailFromText = Mid(tail, 3, Len(tail))
         ElseIf Left(tail, 1) = " " Then
            Dim colonAt As Integer = InStr(tail, ": ")
            If colonAt > 0 Then
               DetailFromText = Mid(tail, colonAt + 2, Len(tail))
            Else
               DetailFromText = ""
            End If
         Else
            DetailFromText = pText
         End If
      End Function

      Shared Function TailAfterKind(pText As String) As String
         Dim marker As Integer = InStr(pText, " failed [")
         If marker <= 0 Then
            TailAfterKind = ""
            Exit Function
         End If
         Dim rest As String = Mid(pText, marker + 9, Len(pText))
         Dim finish As Integer = InStr(rest, "]")
         If finish <= 0 Then
            TailAfterKind = ""
         Else
            TailAfterKind = Mid(rest, finish + 1, Len(rest))
         End If
      End Function

      Shared Function KindFromName(pName As String) As FtpErrorKind
         Select Case pName
            Case "InvalidArgument"
               KindFromName = FtpErrorKind.InvalidArgument()
            Case "NotConnected"
               KindFromName = FtpErrorKind.NotConnected()
            Case "ConnectionFailed"
               KindFromName = FtpErrorKind.ConnectionFailed()
            Case "AuthenticationFailed"
               KindFromName = FtpErrorKind.AuthenticationFailed()
            Case "NotFound"
               KindFromName = FtpErrorKind.NotFound()
            Case "AlreadyExists"
               KindFromName = FtpErrorKind.AlreadyExists()
            Case "PermissionDenied"
               KindFromName = FtpErrorKind.PermissionDenied()
            Case "Timeout"
               KindFromName = FtpErrorKind.Timeout()
            Case "Cancelled"
               KindFromName = FtpErrorKind.Cancelled()
            Case "NotSupported"
               KindFromName = FtpErrorKind.NotSupported()
            Case "TransferFailed"
               KindFromName = FtpErrorKind.TransferFailed()
            Case "LocalIoFailed"
               KindFromName = FtpErrorKind.LocalIoFailed()
            Case Else
               KindFromName = FtpErrorKind.Unknown()
         End Select
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
