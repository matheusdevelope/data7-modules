Imports mod_tobject
Imports ftp_enums
Imports ftp_exception
Imports ftp_error_info
Imports ftp_int64
Imports ftp_clock
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_transfer_context

Namespace ftp_chunk_pump

   ' Copies a source into a sink chunk by chunk, reporting progress and polling cancel/pause between chunks.
   ' Exceptions from the streams propagate; the caller closes the streams and cleans up partial data.
   ' With pContext.AdaptiveChunk the chunk is resized after each measurement window so that one chunk
   ' takes about pContext.ChunkTargetMs at the measured rate (bigger writes keep the socket buffer full,
   ' the time cap keeps progress and cancellation responsive).
   Class FtpChunkPump
      Inherits TTObject

      Transferred As Int64
      Stopped As Boolean
      ' Chunk size at the end of the run and how many times it changed.
      CurrentChunkSize As Long
      Adjustments As Integer
      Private _chunkSize As Long

      Sub New(pChunkSize As Long)
         MyBase.New()
         me._chunkSize = pChunkSize
         If me._chunkSize < 1024 Then
            me._chunkSize = 1024
         End If
         me.Transferred = FtpInt64.Zero()
         me.Stopped = False
         me.CurrentChunkSize = me._chunkSize
         me.Adjustments = 0
      End Sub

      ' True when the source was fully copied, False when cancelled.
      Function Run(pSource As FtpByteSource, pSink As FtpByteSink, pContext As FtpTransferContext) As Boolean
         Dim adaptive As Boolean = pContext.AdaptiveChunk
         Dim sizeNow As Long = me._chunkSize
         If adaptive Then
            sizeNow = FtpChunkPump.Clamp(sizeNow, pContext.MinChunkSize, pContext.MaxChunkSize)
         End If
         Dim chunk As New FtpBuffer(sizeNow)
         Dim running As Boolean = True
         Dim got As Long = 0
         Dim errFtp As Boolean = False
         Dim errKind As FtpErrorKind = Null
         Dim errText As String = ""
         Dim windowBytes As Int64 = FtpInt64.Zero()
         Dim windowStart As Long = FtpClock.Ticks()
         Dim windowMs As Long = 0
         Dim nextSize As Long = 0
         me.Transferred = FtpInt64.Zero()
         me.Stopped = False
         me.Adjustments = 0
         me.CurrentChunkSize = sizeNow
         pContext.ReportChunkSize(sizeNow)
         Try
            While running
               If pContext.ShouldCancel() Then
                  me.Stopped = True
                  running = False
               ElseIf pContext.PauseRequested() Then
                  If Not pContext.WaitWhilePaused() Then
                     me.Stopped = True
                     running = False
                  End If
                  windowBytes = FtpInt64.Zero()
                  windowStart = FtpClock.Ticks()
               Else
                  got = pSource.ReadInto(chunk)
                  If got <= 0 Then
                     running = False
                  Else
                     pSink.WriteFrom(chunk, got)
                     me.Transferred = me.Transferred + FtpInt64.FromLong(got)
                     pContext.Report(me.Transferred)
                     If adaptive Then
                        windowBytes = windowBytes + FtpInt64.FromLong(got)
                        windowMs = FtpClock.ElapsedSince(windowStart)
                        If windowMs >= pContext.ChunkTargetMs Then
                           nextSize = FtpChunkPump.NextChunkSize(sizeNow, windowBytes, windowMs, pContext.ChunkTargetMs, pContext.MinChunkSize, pContext.MaxChunkSize)
                           If FtpChunkPump.WorthResizing(sizeNow, nextSize) Then
                              chunk.Free()
                              chunk = New FtpBuffer(nextSize)
                              sizeNow = nextSize
                              me.CurrentChunkSize = sizeNow
                              me.Adjustments = me.Adjustments + 1
                              pContext.ReportChunkSize(sizeNow)
                           End If
                           windowBytes = FtpInt64.Zero()
                           windowStart = FtpClock.Ticks()
                        End If
                     End If
                  End If
               End If
            End While
         Catch ex As Exception
            errFtp = (ex.ClassName() = "FtpException")
            errText = ex.Message
            errKind = FtpErrorInfo.KindFromText(errText)
            chunk.Free()
            If errFtp Then
               Throw New FtpException(errKind, FtpErrorInfo.OperationFromText(errText), FtpErrorInfo.PathFromText(errText), FtpErrorInfo.DetailFromText(errText))
            Else
               Throw New Exception(errText)
            End If
         End Try
         chunk.Free()
         Run = Not me.Stopped
      End Function

      ' Size that moves the next chunk in about pTargetMs at the rate measured over the window.
      ' Grows at most 2x and shrinks at most 2x per window, aligned to 4 KB, within pMin..pMax.
      Shared Function NextChunkSize(pCurrent As Long, pWindowBytes As Int64, pWindowMs As Long, pTargetMs As Long, pMin As Long, pMax As Long) As Long
         If pWindowMs <= 0 Then
            NextChunkSize = FtpChunkPump.Clamp(pCurrent, pMin, pMax)
            Exit Function
         End If
         Dim rate As Double = FtpInt64.ToDouble(pWindowBytes) * 1000 / pWindowMs
         Dim ideal As Double = rate * pTargetMs / 1000
         Dim upper As Double = CDbl(pCurrent) * 2
         Dim lower As Double = CDbl(pCurrent) / 2
         If ideal > upper Then
            ideal = upper
         End If
         If ideal < lower Then
            ideal = lower
         End If
         Dim aligned As Long = CInt(Int(FtpInt64.ClampToLong(ideal) / 4096)) * 4096
         NextChunkSize = FtpChunkPump.Clamp(aligned, pMin, pMax)
      End Function

      ' Ignores changes under 25% to avoid reallocating the buffer for noise.
      Shared Function WorthResizing(pCurrent As Long, pNext As Long) As Boolean
         Dim delta As Double = CDbl(pNext) - CDbl(pCurrent)
         If delta < 0 Then
            delta = 0 - delta
         End If
         WorthResizing = (delta * 4 >= CDbl(pCurrent)) And (pNext <> pCurrent)
      End Function

      Shared Function Clamp(pValue As Long, pMin As Long, pMax As Long) As Long
         Dim result As Long = pValue
         If result > pMax Then
            result = pMax
         End If
         If result < pMin Then
            result = pMin
         End If
         If result < 1024 Then
            result = 1024
         End If
         Clamp = result
      End Function

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
