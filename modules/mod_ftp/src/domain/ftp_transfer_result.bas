Imports Collections
Imports mod_tobject
Imports ftp_enums
Imports ftp_int64

Namespace ftp_transfer_result

   Class FtpTransferResult
      Inherits TTObject

      Status As FtpTransferStatus
      Direction As FtpTransferDirection
      LocalPath As String
      RemotePath As String
      BytesTransferred As Int64
      TotalBytes As Int64
      ElapsedMs As Long
      ErrorMessage As String
      ' Null unless Status is Failed.
      ErrorKind As FtpErrorKind
      ' Bytes that were already at the destination when the transfer started (ResumePartial); 0 otherwise.
      ResumedFrom As Int64
      ' Attempts made (1 without retries; 0 when nothing had to be transferred).
      Attempts As Integer
      ' Offsets where the destination was continued (initial resume and every retry), in order.
      Private _seams As StringList

      Sub New(pDirection As FtpTransferDirection, pLocalPath As String, pRemotePath As String)
         MyBase.New()
         me.Status = FtpTransferStatus.Completed()
         me.Direction = pDirection
         me.LocalPath = pLocalPath
         me.RemotePath = pRemotePath
         me.BytesTransferred = FtpInt64.Zero()
         me.TotalBytes = FtpInt64.Zero()
         me.ElapsedMs = 0
         me.ErrorMessage = ""
         me.ErrorKind = Null
         me.ResumedFrom = FtpInt64.Zero()
         me.Attempts = 0
         me._seams = New StringList()
      End Sub

      ' Records that the destination was continued at pOffset; duplicates and offsets <= 0 are ignored.
      Sub AddSeam(pOffset As Int64)
         If pOffset <= 0 Then
            Exit Sub
         End If
         Dim offsetText As String = pOffset.ToString()
         If me._seams.IndexOf(offsetText) < 0 Then
            me._seams.Add(offsetText)
         End If
      End Sub

      ' The destination was rewritten from byte 0: earlier seams no longer exist.
      Sub ClearSeams()
         me._seams.Clear()
      End Sub

      Function SeamCount() As Integer
         SeamCount = me._seams.Count
      End Function

      Function SeamAt(pIndex As Integer) As Int64
         SeamAt = FtpInt64.Parse(me._seams.Strings(pIndex))
      End Function

      Function SeamsText() As String
         Dim joined As String = ""
         Dim i As Integer
         For i = 0 To me._seams.Count - 1
            If i > 0 Then
               joined = joined & ", "
            End If
            joined = joined & me._seams.Strings(i)
         Next
         SeamsText = joined
      End Function

      Function IsCompleted() As Boolean
         IsCompleted = me.Status.IsValue(FtpTransferStatus.Completed())
      End Function

      Function IsCancelled() As Boolean
         IsCancelled = me.Status.IsValue(FtpTransferStatus.Cancelled())
      End Function

      Function IsSkipped() As Boolean
         IsSkipped = me.Status.IsValue(FtpTransferStatus.Skipped())
      End Function

      Function IsFailed() As Boolean
         IsFailed = me.Status.IsValue(FtpTransferStatus.Failed())
      End Function

      Sub MarkFailed(pKind As FtpErrorKind, pMessage As String)
         me.Status = FtpTransferStatus.Failed()
         me.ErrorKind = pKind
         me.ErrorMessage = pMessage
      End Sub

      Overrides Function ToString() As String
         With me.BuildLogger("FtpTransferResult")
            .PropStr("Status", me.Status.AsString)
            .PropStr("Direction", me.Direction.AsString)
            .PropStr("LocalPath", me.LocalPath)
            .PropStr("RemotePath", me.RemotePath)
            .PropStr("Bytes", me.BytesTransferred.ToString() & "/" & me.TotalBytes.ToString())
            .PropStr("ElapsedMs", CStr(me.ElapsedMs))
            .PropStr("ResumedFrom", me.ResumedFrom.ToString())
            .PropStr("Attempts", CStr(me.Attempts))
            If me._seams.Count > 0 Then
               .PropStr("Seams", me.SeamsText())
            End If
            If me.ErrorMessage <> "" Then
               .PropStr("Error", me.ErrorMessage)
            End If
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
         me.Status = Null
         me.Direction = Null
         me.ErrorKind = Null
         If Assigned(me._seams) Then
            me._seams.Free()
            me._seams = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
