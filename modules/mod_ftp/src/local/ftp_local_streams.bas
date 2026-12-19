Imports ftp_enums
Imports ftp_errors
Imports ftp_exception
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_kernel32_api

Namespace ftp_local_streams

   ' Reads a local file through a Win32 handle (binary safe).
   Class FtpLocalFileSource
      Inherits FtpByteSource

      Private _handle As Long
      Private _path As String

      ' pHandle must be valid; it is owned and closed by this source.
      Sub New(pHandle As Long, pPath As String)
         MyBase.New()
         me._handle = pHandle
         me._path = pPath
      End Sub

      Overrides Function ReadInto(pBuffer As FtpBuffer) As Long
         Dim got As Long = FtpKernel32.ReadFile(me._handle, pBuffer.Pointer(), pBuffer.Capacity())
         If got < 0 Then
            Dim code As Long = FtpKernel32.LastError()
            pBuffer.Length = 0
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "ReadLocal", "", FtpErrors.LocalReadFailed(me._path), CStr(code))
         End If
         pBuffer.Length = got
         ReadInto = got
      End Function

      Overrides Sub Close()
         If me._handle <> FtpKernel32.InvalidHandle() Then
            FtpKernel32.CloseFile(me._handle)
            me._handle = FtpKernel32.InvalidHandle()
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Writes a local file through a Win32 handle (binary safe).
   Class FtpLocalFileSink
      Inherits FtpByteSink

      Private _handle As Long
      Private _path As String

      ' pHandle must be valid; it is owned and closed by this sink.
      Sub New(pHandle As Long, pPath As String)
         MyBase.New()
         me._handle = pHandle
         me._path = pPath
      End Sub

      Overrides Sub WriteFrom(pBuffer As FtpBuffer, pCount As Long)
         If pCount <= 0 Then
            Exit Sub
         End If
         If Not FtpKernel32.WriteFile(me._handle, pBuffer.Pointer(), pCount) Then
            Dim code As Long = FtpKernel32.LastError()
            Throw New FtpException(FtpErrorKind.LocalIoFailed(), "WriteLocal", "", FtpErrors.LocalWriteFailed(me._path), CStr(code))
         End If
      End Sub

      Overrides Sub Close()
         If me._handle <> FtpKernel32.InvalidHandle() Then
            FtpKernel32.CloseFile(me._handle)
            me._handle = FtpKernel32.InvalidHandle()
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
