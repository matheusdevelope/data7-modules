Imports mod_tobject
Imports ftp_kernel32_api

Namespace ftp_clock

   Class FtpClock
      Inherits TTObject

      Shared Function Ticks() As Long
         Ticks = FtpKernel32.TickCount()
      End Function

      Shared Function ElapsedSince(pStartTicks As Long) As Long
         Dim delta As Long = FtpKernel32.TickCount() - pStartTicks
         If delta < 0 Then
            delta = 0
         End If
         ElapsedSince = delta
      End Function

      ' Blocks the calling thread (no message pumping).
      Shared Sub SleepMs(pMs As Long)
         FtpKernel32.SleepMs(pMs)
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
