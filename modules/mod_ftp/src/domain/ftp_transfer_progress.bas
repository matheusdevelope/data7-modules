Imports mod_tobject
Imports ftp_enums
Imports ftp_int64

Namespace ftp_transfer_progress

   ' Snapshot passed to FtpProgressDel. Owned by the transfer: read it, do not keep or free it.
   Class FtpTransferProgress
      Inherits TTObject

      Direction As FtpTransferDirection
      LocalPath As String
      RemotePath As String
      FileName As String
      Transferred As Int64
      Total As Int64
      Percent As Integer
      BytesPerSecond As Int64
      ElapsedMs As Long
      ' -1 when unknown.
      EtaSeconds As Long
      ' 1-based position inside a batch (folder transfer); 1 of 1 for single files.
      FileIndex As Integer
      FileCount As Integer
      OverallTransferred As Int64
      OverallTotal As Int64
      OverallPercent As Integer
      IsFinal As Boolean
      ' Chunk size in use (the configured ChunkSize until the adaptive pump changes it).
      ChunkSize As Long
      ' True while FtpTransferControl.RequestPause holds the transfer (rate 0, ETA -1).
      IsPaused As Boolean
      ' 1-based attempt number (above 1 after an automatic retry).
      Attempt As Integer

      Sub New()
         MyBase.New()
         me.Direction = FtpTransferDirection.Upload()
         me.LocalPath = ""
         me.RemotePath = ""
         me.FileName = ""
         me.Transferred = FtpInt64.Zero()
         me.Total = FtpInt64.Zero()
         me.Percent = 0
         me.BytesPerSecond = FtpInt64.Zero()
         me.ElapsedMs = 0
         me.EtaSeconds = -1
         me.FileIndex = 1
         me.FileCount = 1
         me.OverallTransferred = FtpInt64.Zero()
         me.OverallTotal = FtpInt64.Zero()
         me.OverallPercent = 0
         me.IsFinal = False
         me.ChunkSize = 0
         me.IsPaused = False
         me.Attempt = 1
      End Sub

      Overrides Function ToString() As String
         Dim text As String = me.Direction.AsString & " " & me.FileName
         text = text & " " & CStr(me.Percent) & "% (" & me.Transferred.ToString() & "/" & me.Total.ToString() & ")"
         text = text & " file " & CStr(me.FileIndex) & "/" & CStr(me.FileCount)
         text = text & " overall " & CStr(me.OverallPercent) & "%"
         ToString = text
      End Function

      Overrides Sub Dispose()
         me.Direction = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
