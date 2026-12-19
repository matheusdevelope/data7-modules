Imports mod_tobject
Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_progress
Imports ftp_transfer_control

Namespace ftp_transfer_options

   Class FtpTransferOptions
      Inherits TTObject

      Mode As FtpTransferMode
      ' Bytes per chunk on streaming engines (progress/cancel granularity). Starting size when AdaptiveChunk is on.
      ChunkSize As Long
      ' Resizes the chunk from the measured rate so each chunk takes about ChunkTargetMs, within MinChunkSize..MaxChunkSize.
      AdaptiveChunk As Boolean
      MinChunkSize As Long
      MaxChunkSize As Long
      ChunkTargetMs As Long
      Overwrite As FtpOverwritePolicy
      OnProgress As FtpProgressDel
      ' Not owned: the consumer creates and frees it.
      Control As FtpTransferControl
      ' Minimum interval between progress events (first and final events are always sent).
      ProgressIntervalMs As Long
      ' Calls Forms.ProcessMessages between chunks (keeps a UI responsive).
      PumpMessages As Boolean
      EnsureLocalDirectory As Boolean
      EnsureRemoteDirectory As Boolean
      ' Removes the partial destination file when a transfer is cancelled or fails (ignored when ResumePartial is on).
      DeletePartialOnFailure As Boolean
      ' Continues from the destination's current size when it is a smaller partial copy (needs an engine with SupportsResume).
      ' A destination already as large as the source counts as done; a larger one follows Overwrite.
      ResumePartial As Boolean
      ' Extra attempts after a connection/timeout/transfer failure. Each retry waits RetryDelayMs, reconnects and
      ' continues from the bytes already at the destination (from zero when the engine cannot resume).
      MaxRetries As Integer
      RetryDelayMs As Long
      ' Folder transfers: keep going after a file fails (the failure is recorded in the report).
      ContinueOnError As Boolean

      ' Absolute ceiling for ChunkSize / MinChunkSize / MaxChunkSize (256 MB). The defaults stay conservative (MaxChunkSize = 16 MB); raise MaxChunkSize explicitly when needed.
      Shared Function HardMaxChunkSize() As Long
         HardMaxChunkSize = 268435456
      End Function

      Sub New()
         MyBase.New()
         me.Defaults()
      End Sub

      ' Copy constructor; pValue = Null gives the defaults.
      Sub New(pValue As FtpTransferOptions)
         MyBase.New()
         me.Defaults()
         me.Assign(pValue)
      End Sub

      Sub Defaults()
         me.Mode = FtpTransferMode.Binary()
         me.ChunkSize = 65536
         me.AdaptiveChunk = False
         me.MinChunkSize = 65536
         me.MaxChunkSize = 16777216
         me.ChunkTargetMs = 250
         me.Overwrite = FtpOverwritePolicy.Overwrite()
         me.OnProgress = Null
         me.Control = Null
         me.ProgressIntervalMs = 200
         me.PumpMessages = False
         me.EnsureLocalDirectory = True
         me.EnsureRemoteDirectory = True
         me.DeletePartialOnFailure = True
         me.ResumePartial = False
         me.MaxRetries = 0
         me.RetryDelayMs = 2000
         me.ContinueOnError = False
      End Sub

      ' Largest MaxRetries accepted by Validate.
      Shared Function HardMaxRetries() As Integer
         HardMaxRetries = 100
      End Function

      ' Partial destinations must survive failures when they can be resumed later.
      Function KeepsPartial() As Boolean
         KeepsPartial = me.ResumePartial Or (Not me.DeletePartialOnFailure)
      End Function

      Sub Assign(pValue As FtpTransferOptions)
         If Assigned(pValue) Then
            me.Mode = pValue.Mode
            me.ChunkSize = pValue.ChunkSize
            me.AdaptiveChunk = pValue.AdaptiveChunk
            me.MinChunkSize = pValue.MinChunkSize
            me.MaxChunkSize = pValue.MaxChunkSize
            me.ChunkTargetMs = pValue.ChunkTargetMs
            me.Overwrite = pValue.Overwrite
            me.OnProgress = pValue.OnProgress
            me.Control = pValue.Control
            me.ProgressIntervalMs = pValue.ProgressIntervalMs
            me.PumpMessages = pValue.PumpMessages
            me.EnsureLocalDirectory = pValue.EnsureLocalDirectory
            me.EnsureRemoteDirectory = pValue.EnsureRemoteDirectory
            me.DeletePartialOnFailure = pValue.DeletePartialOnFailure
            me.ResumePartial = pValue.ResumePartial
            me.MaxRetries = pValue.MaxRetries
            me.RetryDelayMs = pValue.RetryDelayMs
            me.ContinueOnError = pValue.ContinueOnError
         End If
      End Sub

      Overrides Function Clone() As FtpTransferOptions
         Clone = New FtpTransferOptions(me)
      End Function

      Sub Validate()
         If (me.ChunkSize < 1024) Or (me.ChunkSize > FtpTransferOptions.HardMaxChunkSize()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.ChunkSizeInvalid(me.ChunkSize))
         End If
         If (me.MaxRetries < 0) Or (me.MaxRetries > FtpTransferOptions.HardMaxRetries()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.RetriesInvalid(me.MaxRetries))
         End If
         If (me.RetryDelayMs < 0) Or (me.RetryDelayMs > 600000) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.RetryDelayInvalid(me.RetryDelayMs))
         End If
         If Not me.AdaptiveChunk Then
            Exit Sub
         End If
         If (me.MinChunkSize < 1024) Or (me.MinChunkSize > FtpTransferOptions.HardMaxChunkSize()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.ChunkSizeInvalid(me.MinChunkSize))
         End If
         If (me.MaxChunkSize < me.MinChunkSize) Or (me.MaxChunkSize > FtpTransferOptions.HardMaxChunkSize()) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.ChunkSizeInvalid(me.MaxChunkSize))
         End If
         If (me.ChunkTargetMs < 50) Or (me.ChunkTargetMs > 10000) Then
            Throw New FtpException(FtpErrorKind.InvalidArgument(), "TransferOptions", "", FtpErrors.ChunkTargetInvalid(me.ChunkTargetMs))
         End If
      End Sub

      Overrides Sub Dispose()
         me.Mode = Null
         me.Overwrite = Null
         me.OnProgress = Null
         me.Control = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
