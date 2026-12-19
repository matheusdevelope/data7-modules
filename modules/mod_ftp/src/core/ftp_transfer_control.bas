Imports mod_tobject

' Cooperative cancel and pause shared between the consumer (UI) and a running transfer.
Namespace ftp_transfer_control

   Class FtpTransferControl
      Inherits TTObject

      Private _cancelRequested As Boolean
      Private _cancelled As Boolean
      Private _pauseRequested As Boolean

      Sub New()
         MyBase.New()
         me.Reset()
      End Sub

      ' Stops the transfer at the next chunk boundary (also ends a pause).
      Sub RequestCancel()
         me._cancelRequested = True
      End Sub

      Function CancelRequested() As Boolean
         CancelRequested = me._cancelRequested
      End Function

      Sub MarkCancelled()
         me._cancelled = True
      End Sub

      Function WasCancelled() As Boolean
         WasCancelled = me._cancelled
      End Function

      ' Holds a streaming transfer at the next chunk boundary; the connection stays open.
      Sub RequestPause()
         me._pauseRequested = True
      End Sub

      ' Releases a paused transfer.
      Sub RequestContinue()
         me._pauseRequested = False
      End Sub

      Function PauseRequested() As Boolean
         PauseRequested = me._pauseRequested
      End Function

      Sub Reset()
         me._cancelRequested = False
         me._cancelled = False
         me._pauseRequested = False
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
