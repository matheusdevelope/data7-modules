Imports ftp_enums
Imports ftp_exception
Imports ftp_buffer
Imports ftp_byte_stream

Namespace ftp_faulty_streams

   ' Returns the first chunk of the inner source, then fails (simulates a dropped data connection).
   Class FtpFaultySource
      Inherits FtpByteSource

      Private _inner As FtpByteSource
      Private _reads As Integer

      ' Takes ownership of pInner.
      Sub New(pInner As FtpByteSource)
         MyBase.New()
         me._inner = pInner
         me._reads = 0
      End Sub

      Overrides Function ReadInto(pBuffer As FtpBuffer) As Long
         If me._reads >= 1 Then
            Throw New FtpException(FtpErrorKind.TransferFailed(), "Read", "", "Simulated read failure")
         End If
         me._reads = me._reads + 1
         ReadInto = me._inner.ReadInto(pBuffer)
      End Function

      Overrides Sub Close()
         If Assigned(me._inner) Then
            me._inner.Free()
            me._inner = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Writes the first chunk to the inner sink, then fails (leaves a partial destination).
   Class FtpFaultySink
      Inherits FtpByteSink

      Private _inner As FtpByteSink

      ' Takes ownership of pInner.
      Sub New(pInner As FtpByteSink)
         MyBase.New()
         me._inner = pInner
      End Sub

      Overrides Sub WriteFrom(pBuffer As FtpBuffer, pCount As Long)
         me._inner.WriteFrom(pBuffer, pCount)
         Throw New FtpException(FtpErrorKind.TransferFailed(), "Write", "", "Simulated write failure")
      End Sub

      Overrides Sub Close()
         If Assigned(me._inner) Then
            me._inner.Free()
            me._inner = Null
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
