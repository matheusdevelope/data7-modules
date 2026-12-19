Imports mod_tobject
Imports ftp_enums
Imports ftp_int64
Imports ftp_clock
Imports ftp_transfer_control
Imports ftp_progress_tracker

Namespace ftp_transfer_context

   ' Handed to engines for whole-file transfers: report bytes and poll cancellation.
   ' Engines must call ShouldCancel() between blocks and stop (deleting partial data) when it returns True.
   Class FtpTransferContext
      Inherits TTObject

      Mode As FtpTransferMode
      ChunkSize As Long
      PumpMessages As Boolean
      ' Adaptive chunk sizing (see FtpTransferOptions). Off by default: Min = Max = ChunkSize.
      AdaptiveChunk As Boolean
      MinChunkSize As Long
      MaxChunkSize As Long
      ChunkTargetMs As Long
      ' Bytes already at the destination when this attempt started (resume); added to every Report.
      Offset As Int64
      ' Not owned.
      Private _tracker As FtpProgressTracker
      Private _control As FtpTransferControl

      Sub New(pTracker As FtpProgressTracker, pControl As FtpTransferControl, pMode As FtpTransferMode, pChunkSize As Long, pPumpMessages As Boolean)
         MyBase.New()
         me._tracker = pTracker
         me._control = pControl
         me.Mode = pMode
         me.ChunkSize = pChunkSize
         me.PumpMessages = pPumpMessages
         me.AdaptiveChunk = False
         me.MinChunkSize = pChunkSize
         me.MaxChunkSize = pChunkSize
         me.ChunkTargetMs = 250
         me.Offset = FtpInt64.Zero()
      End Sub

      Sub ConfigureAdaptive(pEnabled As Boolean, pMinChunkSize As Long, pMaxChunkSize As Long, pTargetMs As Long)
         me.AdaptiveChunk = pEnabled
         me.MinChunkSize = pMinChunkSize
         me.MaxChunkSize = pMaxChunkSize
         me.ChunkTargetMs = pTargetMs
      End Sub

      ' Chunk size in use right now (shown in FtpTransferProgress.ChunkSize).
      Sub ReportChunkSize(pSize As Long)
         If Assigned(me._tracker) Then
            me._tracker.SetChunkSize(pSize)
         End If
      End Sub

      Function IsBinary() As Boolean
         IsBinary = me.Mode.IsValue(FtpTransferMode.Binary())
      End Function

      ' pTransferred counts the bytes moved by this attempt; Offset is added before reporting.
      Sub Report(pTransferred As Int64)
         If Assigned(me._tracker) Then
            me._tracker.Report(me.Offset + pTransferred)
         End If
      End Sub

      ' Last reported byte count (Offset included).
      Function Transferred() As Int64
         If Assigned(me._tracker) Then
            Transferred = me._tracker.Transferred()
         Else
            Transferred = FtpInt64.Zero()
         End If
      End Function

      Function ShouldCancel() As Boolean
         If me.PumpMessages Then
            Forms.ProcessMessages()
         End If
         If Assigned(me._control) Then
            ShouldCancel = me._control.CancelRequested()
         Else
            ShouldCancel = False
         End If
      End Function

      Function PauseRequested() As Boolean
         If Assigned(me._control) Then
            PauseRequested = me._control.PauseRequested()
         Else
            PauseRequested = False
         End If
      End Function

      ' Blocks while the consumer keeps the transfer paused, emitting progress with IsPaused = True every
      ' ProgressIntervalMs (the delegate may call RequestContinue/RequestCancel). False when cancelled meanwhile.
      Function WaitWhilePaused() As Boolean
         If Not me.PauseRequested() Then
            WaitWhilePaused = True
            Exit Function
         End If
         Dim stopNow As Boolean = me.ShouldCancel()
         If Assigned(me._tracker) Then
            me._tracker.SetPaused(True)
         End If
         While me.PauseRequested() And (Not stopNow)
            FtpClock.SleepMs(50)
            stopNow = me.ShouldCancel()
            If Assigned(me._tracker) Then
               me._tracker.Heartbeat()
            End If
         End While
         If Assigned(me._tracker) Then
            me._tracker.SetPaused(False)
         End If
         WaitWhilePaused = Not stopNow
      End Function

      Sub MarkCancelled()
         If Assigned(me._control) Then
            me._control.MarkCancelled()
         End If
      End Sub

      Overrides Sub Dispose()
         me.Mode = Null
         me._tracker = Null
         me._control = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
