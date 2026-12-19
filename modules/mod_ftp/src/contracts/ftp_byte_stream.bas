Imports mod_tobject
Imports ftp_buffer

Namespace ftp_byte_stream

   ' Sequential byte producer (remote file opened for reading, local file, memory).
   MustInherit Class FtpByteSource
      Inherits TTObject

      Sub New()
         MyBase.New()
      End Sub

      ' Fills pBuffer from offset 0 up to its Capacity, sets pBuffer.Length and returns it. 0 means end of data.
      Overridable Function ReadInto(pBuffer As FtpBuffer) As Long
         Throw New Exception("FtpByteSource.ReadInto must be implemented.")
      End Function

      ' Releases the underlying resource. Must be safe to call more than once.
      Overridable Sub Close()
      End Sub

      Overrides Sub Dispose()
         me.Close()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Sequential byte consumer (remote file opened for writing, local file, memory).
   MustInherit Class FtpByteSink
      Inherits TTObject

      Sub New()
         MyBase.New()
      End Sub

      ' Writes the first pCount bytes of pBuffer. Throws FtpException on failure.
      Overridable Sub WriteFrom(pBuffer As FtpBuffer, pCount As Long)
         Throw New Exception("FtpByteSink.WriteFrom must be implemented.")
      End Sub

      ' Flushes and releases the underlying resource. Must be safe to call more than once.
      Overridable Sub Close()
      End Sub

      Overrides Sub Dispose()
         me.Close()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
