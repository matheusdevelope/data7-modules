Imports mod_tobject
Imports ftp_enums
Imports ftp_int64
Imports ftp_clock
Imports ftp_path
Imports ftp_transfer_options
Imports ftp_transfer_progress

Namespace ftp_progress_tracker

   ' Computes rate/ETA/percent and throttles FtpProgressDel calls.
   ' Batch mode (folder transfers) adds overall counters on top of the per-file values.
   Class FtpProgressTracker
      Inherits TTObject

      Private _progress As FtpTransferProgress
      ' Not owned. The delegate is invoked straight from its field (copying delegates loses the method pointer).
      Private _options As FtpTransferOptions
      Private _intervalMs As Long
      Private _startTick As Long
      Private _lastEmitTick As Long
      Private _batch As Boolean
      Private _overallBase As Int64
      Private _events As Integer
      ' Rate/ETA are measured from this point (resumed bytes and pauses do not inflate or dilute the rate).
      Private _rateBase As Int64
      Private _rateTick As Long

      ' pOptions supplies OnProgress and ProgressIntervalMs; it may be Null (no events).
      Sub New(pOptions As FtpTransferOptions)
         MyBase.New()
         me._progress = New FtpTransferProgress()
         me._options = pOptions
         me._intervalMs = 0
         If Assigned(pOptions) Then
            me._intervalMs = pOptions.ProgressIntervalMs
         End If
         If me._intervalMs < 0 Then
            me._intervalMs = 0
         End If
         me._startTick = FtpClock.Ticks()
         me._lastEmitTick = me._startTick
         me._batch = False
         me._overallBase = FtpInt64.Zero()
         me._events = 0
         me._rateBase = FtpInt64.Zero()
         me._rateTick = me._startTick
      End Sub

      ' Folder transfers: position of the next file and aggregate totals.
      Sub SetBatch(pFileIndex As Integer, pFileCount As Integer, pOverallBase As Int64, pOverallTotal As Int64)
         me._batch = True
         me._progress.FileIndex = pFileIndex
         me._progress.FileCount = pFileCount
         me._overallBase = pOverallBase
         me._progress.OverallTotal = pOverallTotal
      End Sub

      ' Starts a file and emits the 0% event.
      Sub BeginFile(pDirection As FtpTransferDirection, pLocalPath As String, pRemotePath As String, pTotal As Int64)
         me._progress.Direction = pDirection
         me._progress.LocalPath = pLocalPath
         me._progress.RemotePath = pRemotePath
         If pRemotePath <> "" Then
            me._progress.FileName = FtpPath.NameOf(pRemotePath)
         Else
            me._progress.FileName = FtpPath.NameOf(pLocalPath)
         End If
         me._progress.Total = pTotal
         me._progress.IsFinal = False
         me._progress.IsPaused = False
         me._progress.Attempt = 1
         If Not me._batch Then
            me._progress.FileIndex = 1
            me._progress.FileCount = 1
            me._progress.OverallTotal = pTotal
         End If
         me._startTick = FtpClock.Ticks()
         me._rateBase = FtpInt64.Zero()
         me._rateTick = me._startTick
         me.Update(FtpInt64.Zero())
         me.Emit()
      End Sub

      Sub SetChunkSize(pSize As Long)
         me._progress.ChunkSize = pSize
      End Sub

      ' Starts an attempt at pBytes already transferred (resume/retry); the rate restarts from here.
      Sub BeginAttempt(pAttempt As Integer, pBytes As Int64)
         me._progress.Attempt = pAttempt
         me.SetBaseline(pBytes)
         me.Update(pBytes)
      End Sub

      Sub SetBaseline(pBytes As Int64)
         me._rateBase = pBytes
         me._rateTick = FtpClock.Ticks()
      End Sub

      ' Enters/leaves the paused state and always emits; leaving restarts the rate measurement.
      Sub SetPaused(pPaused As Boolean)
         me._progress.IsPaused = pPaused
         If Not pPaused Then
            me.SetBaseline(me._progress.Transferred)
         End If
         me.Update(me._progress.Transferred)
         me.Emit()
      End Sub

      ' Throttled event without new bytes (keeps the consumer informed while paused).
      Sub Heartbeat()
         me.Report(me._progress.Transferred)
      End Sub

      ' Records progress and emits when the throttle interval has elapsed.
      Sub Report(pTransferred As Int64)
         me.Update(pTransferred)
         If FtpClock.ElapsedSince(me._lastEmitTick) >= me._intervalMs Then
            me.Emit()
         End If
      End Sub

      ' Emits the final event of the current file (always delivered).
      Sub Finish(pTransferred As Int64)
         me.Update(pTransferred)
         me._progress.IsFinal = True
         me.Emit()
      End Sub

      Function ElapsedMs() As Long
         ElapsedMs = FtpClock.ElapsedSince(me._startTick)
      End Function

      Function Transferred() As Int64
         Transferred = me._progress.Transferred
      End Function

      ' Number of delegate calls made so far (diagnostics/tests).
      Function EventCount() As Integer
         EventCount = me._events
      End Function

      ' Live snapshot (owned by the tracker).
      Function Current() As FtpTransferProgress
         Current = me._progress
      End Function

      Private Sub Update(pTransferred As Int64)
         Dim elapsed As Long = FtpClock.ElapsedSince(me._startTick)
         me._progress.Transferred = pTransferred
         me._progress.ElapsedMs = elapsed
         me._progress.Percent = FtpInt64.Percent(pTransferred, me._progress.Total)
         Dim moved As Int64 = pTransferred - me._rateBase
         If moved < 0 Then
            moved = FtpInt64.Zero()
         End If
         If me._progress.IsPaused Then
            me._progress.BytesPerSecond = FtpInt64.Zero()
            me._progress.EtaSeconds = -1
         Else
            me._progress.BytesPerSecond = FtpInt64.BytesPerSecond(moved, FtpClock.ElapsedSince(me._rateTick))
            me._progress.EtaSeconds = FtpInt64.EtaSeconds(pTransferred, me._progress.Total, me._progress.BytesPerSecond)
         End If
         me._progress.OverallTransferred = me._overallBase + pTransferred
         me._progress.OverallPercent = FtpInt64.Percent(me._progress.OverallTransferred, me._progress.OverallTotal)
      End Sub

      Private Sub Emit()
         me._lastEmitTick = FtpClock.Ticks()
         If Not Assigned(me._options) Then
            Exit Sub
         End If
         If me._options.OnProgress <> Null Then
            me._events = me._events + 1
            me._options.OnProgress(me._progress)
         End If
      End Sub

      Overrides Sub Dispose()
         me._options = Null
         If Assigned(me._progress) Then
            me._progress.Free()
            me._progress = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
