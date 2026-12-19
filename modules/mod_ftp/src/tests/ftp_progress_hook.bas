Imports mod_tobject
Imports ftp_transfer_control
Imports ftp_transfer_progress

Namespace ftp_progress_hook

   ' Records progress events; optionally requests cancel/pause/continue after N events.
   Class FtpProgressHook
      Inherits TTObject

      Events As Integer
      LastPercent As Integer
      LastOverallPercent As Integer
      MaxFileIndex As Integer
      SawFinal As Boolean
      ' Events delivered with IsPaused = True and the highest Attempt seen.
      PausedEvents As Integer
      MaxAttempt As Integer
      ' 0 = never cancel.
      CancelAtEvent As Integer
      ' 0 = never pause.
      PauseAtEvent As Integer
      ' Requests continue after this many paused events (0 = never).
      ContinueAfterPausedEvents As Integer
      ' Not owned.
      Control As FtpTransferControl

      Sub New()
         MyBase.New()
         me.Control = Null
         me.Reset()
      End Sub

      Sub Reset()
         me.Events = 0
         me.LastPercent = -1
         me.LastOverallPercent = -1
         me.MaxFileIndex = 0
         me.SawFinal = False
         me.PausedEvents = 0
         me.MaxAttempt = 0
         me.CancelAtEvent = 0
         me.PauseAtEvent = 0
         me.ContinueAfterPausedEvents = 0
      End Sub

      Sub OnProgress(pProgress As FtpTransferProgress)
         me.Events = me.Events + 1
         me.LastPercent = pProgress.Percent
         me.LastOverallPercent = pProgress.OverallPercent
         If pProgress.FileIndex > me.MaxFileIndex Then
            me.MaxFileIndex = pProgress.FileIndex
         End If
         If pProgress.Attempt > me.MaxAttempt Then
            me.MaxAttempt = pProgress.Attempt
         End If
         If pProgress.IsFinal Then
            me.SawFinal = True
         End If
         If Not Assigned(me.Control) Then
            Exit Sub
         End If
         If pProgress.IsPaused Then
            me.PausedEvents = me.PausedEvents + 1
            If (me.ContinueAfterPausedEvents > 0) And (me.PausedEvents >= me.ContinueAfterPausedEvents) Then
               me.Control.RequestContinue()
            End If
         End If
         If (me.PauseAtEvent > 0) And (me.Events = me.PauseAtEvent) Then
            me.Control.RequestPause()
         End If
         If (me.CancelAtEvent > 0) And (me.Events >= me.CancelAtEvent) Then
            me.Control.RequestCancel()
         End If
      End Sub

      Overrides Sub Dispose()
         me.Control = Null
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
