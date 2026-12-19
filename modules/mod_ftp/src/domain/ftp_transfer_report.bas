Imports mod_tobject
Imports mod_tlist
Imports ftp_enums
Imports ftp_int64
Imports ftp_transfer_result

Namespace ftp_transfer_report

   ' Outcome of a folder (multi-file) transfer. Owns its results.
   Class FtpTransferReport
      Inherits TTObject

      Direction As FtpTransferDirection
      LocalRoot As String
      RemoteRoot As String
      ElapsedMs As Long
      DirectoriesCreated As Integer
      Private _results As TTList<FtpTransferResult>

      Sub New(pDirection As FtpTransferDirection, pLocalRoot As String, pRemoteRoot As String)
         MyBase.New()
         me.Direction = pDirection
         me.LocalRoot = pLocalRoot
         me.RemoteRoot = pRemoteRoot
         me.ElapsedMs = 0
         me.DirectoriesCreated = 0
         me._results = New TTList<FtpTransferResult>()
      End Sub

      Sub Add(pResult As FtpTransferResult)
         If Assigned(pResult) Then
            me._results.Push(pResult)
         End If
      End Sub

      Function Count() As Integer
         Count = me._results.Length
      End Function

      Function ResultAt(pIndex As Integer) As FtpTransferResult
         ResultAt = me._results.Take(pIndex)
      End Function

      Function CountByStatus(pStatus As FtpTransferStatus) As Integer
         Dim total As Integer = 0
         Dim i As Integer
         For i = 0 To me._results.Length - 1
            If me._results.Take(i).Status.IsValue(pStatus) Then
               total = total + 1
            End If
         Next
         CountByStatus = total
      End Function

      Function CompletedCount() As Integer
         CompletedCount = me.CountByStatus(FtpTransferStatus.Completed())
      End Function

      Function SkippedCount() As Integer
         SkippedCount = me.CountByStatus(FtpTransferStatus.Skipped())
      End Function

      Function FailedCount() As Integer
         FailedCount = me.CountByStatus(FtpTransferStatus.Failed())
      End Function

      Function CancelledCount() As Integer
         CancelledCount = me.CountByStatus(FtpTransferStatus.Cancelled())
      End Function

      Function TotalBytes() As Int64
         Dim total As Int64 = FtpInt64.Zero()
         Dim i As Integer
         For i = 0 To me._results.Length - 1
            total = total + me._results.Take(i).BytesTransferred
         Next
         TotalBytes = total
      End Function

      ' Completed when nothing failed or was cancelled.
      Function IsSuccess() As Boolean
         IsSuccess = (me.FailedCount() = 0) And (me.CancelledCount() = 0)
      End Function

      Function WasCancelled() As Boolean
         WasCancelled = (me.CancelledCount() > 0)
      End Function

      Overrides Function ToString() As String
         With me.BuildLogger("FtpTransferReport")
            .PropStr("Direction", me.Direction.AsString)
            .PropStr("LocalRoot", me.LocalRoot)
            .PropStr("RemoteRoot", me.RemoteRoot)
            .PropStr("Files", CStr(me.Count()))
            .PropStr("Completed", CStr(me.CompletedCount()))
            .PropStr("Skipped", CStr(me.SkippedCount()))
            .PropStr("Failed", CStr(me.FailedCount()))
            .PropStr("Cancelled", CStr(me.CancelledCount()))
            .PropStr("Bytes", me.TotalBytes().ToString())
            .PropStr("ElapsedMs", CStr(me.ElapsedMs))
            ToString = .Text()
            .Free()
         End With
      End Function

      Overrides Sub Dispose()
         me.Direction = Null
         If Assigned(me._results) Then
            me._results.Free()
            me._results = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
