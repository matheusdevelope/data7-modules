Imports mod_tobject
Imports ftp_enums
Imports ftp_wininet_constants

Namespace ftp_wininet_error_mapper

   ' Translates WinINet GetLastError codes and FTP server replies into FtpErrorKind / FtpException.
   Class FtpWinInetErrorMapper
      Inherits TTObject

      Shared Function MapError(pNativeCode As Long, pServerResponse As String, pOperation As String) As FtpErrorKind
         If (pNativeCode = FtpWinInetConstants.ErrorInternetIncorrectUserName()) Or (pNativeCode = FtpWinInetConstants.ErrorInternetIncorrectPassword()) Or (pNativeCode = FtpWinInetConstants.ErrorInternetLoginFailure()) Then
            MapError = FtpErrorKind.AuthenticationFailed()
            Exit Function
         End If
         If pNativeCode = FtpWinInetConstants.ErrorInternetTimeout() Then
            MapError = FtpErrorKind.Timeout()
            Exit Function
         End If
         If (pNativeCode = FtpWinInetConstants.ErrorInternetNameNotResolved()) Or (pNativeCode = FtpWinInetConstants.ErrorInternetCannotConnect()) Then
            MapError = FtpErrorKind.ConnectionFailed()
            Exit Function
         End If
         If pNativeCode = FtpWinInetConstants.ErrorInternetOperationCancelled() Then
            MapError = FtpErrorKind.Cancelled()
            Exit Function
         End If
         If (pNativeCode = FtpWinInetConstants.ErrorFileNotFound()) Or (pNativeCode = FtpWinInetConstants.ErrorPathNotFound()) Then
            MapError = FtpErrorKind.NotFound()
            Exit Function
         End If
         If (pNativeCode = FtpWinInetConstants.ErrorFileExists()) Or (pNativeCode = FtpWinInetConstants.ErrorAlreadyExists()) Then
            MapError = FtpErrorKind.AlreadyExists()
            Exit Function
         End If
         If pNativeCode = FtpWinInetConstants.ErrorAccessDenied() Then
            MapError = FtpErrorKind.PermissionDenied()
            Exit Function
         End If
         If (pNativeCode = FtpWinInetConstants.ErrorInternetConnectionAborted()) Or (pNativeCode = FtpWinInetConstants.ErrorInternetConnectionReset()) Or (pNativeCode = FtpWinInetConstants.ErrorFtpDropped()) Or (pNativeCode = FtpWinInetConstants.ErrorFtpTransferInProgress()) Then
            If pOperation = "Connect" Then
               MapError = FtpErrorKind.ConnectionFailed()
            Else
               MapError = FtpErrorKind.TransferFailed()
            End If
            Exit Function
         End If

         Dim fromReply As FtpErrorKind = FtpWinInetErrorMapper.MapServerReply(pServerResponse, pOperation)
         If Not fromReply.IsValue(FtpErrorKind.Unknown()) Then
            MapError = fromReply
            Exit Function
         End If

         If pOperation = "Connect" Then
            MapError = FtpErrorKind.ConnectionFailed()
         ElseIf (pOperation = "Read") Or (pOperation = "Write") Or (pOperation = "OpenRead") Or (pOperation = "OpenWrite") Or (pOperation = "UploadFile") Or (pOperation = "DownloadFile") Then
            MapError = FtpErrorKind.TransferFailed()
         Else
            MapError = FtpErrorKind.Unknown()
         End If
      End Function

      ' Inspects the last 3-digit FTP status line in pServerResponse.
      Shared Function MapServerReply(pServerResponse As String, pOperation As String) As FtpErrorKind
         Dim lastLine As String = FtpWinInetErrorMapper.LastReplyLine(pServerResponse)
         If lastLine = "" Then
            MapServerReply = FtpErrorKind.Unknown()
            Exit Function
         End If
         Dim replyCode As String = Left(lastLine, 3)
         Dim lower As String = LCase(lastLine)

         If replyCode = "530" Then
            MapServerReply = FtpErrorKind.AuthenticationFailed()
            Exit Function
         End If
         If replyCode = "421" Then
            MapServerReply = FtpErrorKind.ConnectionFailed()
            Exit Function
         End If
         If (replyCode = "521") Or (InStr(lower, "already exists") > 0) Or (InStr(lower, "file exists") > 0) Or (InStr(lower, "destination exists") > 0) Then
            MapServerReply = FtpErrorKind.AlreadyExists()
            Exit Function
         End If
         If (InStr(lower, "not empty") > 0) Or (InStr(lower, "permission") > 0) Or (InStr(lower, "access denied") > 0) Or (InStr(lower, "access is denied") > 0) Or (InStr(lower, "prohibited") > 0) Or (InStr(lower, "forbidden") > 0) Then
            MapServerReply = FtpErrorKind.PermissionDenied()
            Exit Function
         End If
         If (InStr(lower, "no such") > 0) Or (InStr(lower, "not found") > 0) Or (InStr(lower, "cannot find") > 0) Or (InStr(lower, "does not exist") > 0) Or (InStr(lower, "doesn't exist") > 0) Then
            MapServerReply = FtpErrorKind.NotFound()
            Exit Function
         End If
         If replyCode = "550" Then
            If pOperation = "MakeDirectory" Then
               MapServerReply = FtpErrorKind.AlreadyExists()
            ElseIf pOperation = "RemoveDirectory" Then
               MapServerReply = FtpErrorKind.PermissionDenied()
            Else
               MapServerReply = FtpErrorKind.NotFound()
            End If
            Exit Function
         End If
         If (replyCode = "553") Or (replyCode = "532") Then
            MapServerReply = FtpErrorKind.PermissionDenied()
            Exit Function
         End If
         If (replyCode = "425") Or (replyCode = "426") Or (replyCode = "450") Or (replyCode = "451") Or (replyCode = "452") Or (replyCode = "552") Then
            MapServerReply = FtpErrorKind.TransferFailed()
            Exit Function
         End If
         MapServerReply = FtpErrorKind.Unknown()
      End Function

      ' Extracts the last line in pResponse that starts with three ASCII digits.
      Shared Function LastReplyLine(pResponse As String) As String
         Dim best As String = ""
         Dim rest As String = Trim(pResponse)
         Dim lineText As String = ""
         Dim lfPos As Integer = 0
         While rest <> ""
            lfPos = InStr(rest, Chr(10))
            If lfPos = 0 Then
               lineText = rest
               rest = ""
            Else
               lineText = Left(rest, lfPos - 1)
               rest = Mid(rest, lfPos + 1, Len(rest))
            End If
            If Right(lineText, 1) = Chr(13) Then
               lineText = Left(lineText, Len(lineText) - 1)
            End If
            lineText = Trim(lineText)
            If FtpWinInetErrorMapper.StartsWithReplyCode(lineText) Then
               best = lineText
            End If
         End While
         LastReplyLine = best
      End Function

      Shared Function StartsWithReplyCode(pLine As String) As Boolean
         If Len(pLine) < 3 Then
            StartsWithReplyCode = False
            Exit Function
         End If
         Dim digits As String = "0123456789"
         Dim d1 As Boolean = InStr(digits, Mid(pLine, 1, 1)) > 0
         Dim d2 As Boolean = InStr(digits, Mid(pLine, 2, 1)) > 0
         Dim d3 As Boolean = InStr(digits, Mid(pLine, 3, 1)) > 0
         StartsWithReplyCode = d1 And d2 And d3
      End Function

      Shared Function BuildDetail(pNativeCode As Long, pServerResponse As String, pOperation As String) As String
         Dim lastLine As String = FtpWinInetErrorMapper.LastReplyLine(pServerResponse)
         If lastLine <> "" Then
            BuildDetail = "WinINet " & pOperation & " error " & CStr(pNativeCode) & " - " & lastLine
         Else
            BuildDetail = "WinINet " & pOperation & " error " & CStr(pNativeCode)
         End If
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
