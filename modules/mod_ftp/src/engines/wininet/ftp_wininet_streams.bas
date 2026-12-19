Imports ftp_enums
Imports ftp_exception
Imports ftp_buffer
Imports ftp_byte_stream
Imports ftp_wininet_api
Imports ftp_wininet_error_mapper

Namespace ftp_wininet_streams

   ' Streams a remote FTP file opened with FtpOpenFileA(GENERIC_READ).
   Class FtpWinInetSource
      Inherits FtpByteSource

      Private _handle As Long
      Private _remotePath As String
      Private _codePage As Long

      Sub New(pHandle As Long, pRemotePath As String, pCodePage As Long)
         MyBase.New()
         me._handle = pHandle
         me._remotePath = pRemotePath
         me._codePage = pCodePage
      End Sub

      Overrides Function ReadInto(pBuffer As FtpBuffer) As Long
         Dim got As Long = 0
         Dim errCode As Long = 0
         If Not FtpWinInetApi.ReadBytes(me._handle, pBuffer.Pointer(), pBuffer.Capacity(), got, errCode) Then
            Dim resp As String = FtpWinInetApi.LastServerResponse(me._codePage)
            Dim kind As FtpErrorKind = FtpWinInetErrorMapper.MapError(errCode, resp, "Read")
            Dim detail As String = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "Read")
            Throw New FtpException(kind, "Read", me._remotePath, detail, CStr(errCode), resp)
         End If
         pBuffer.Length = got
         ReadInto = got
      End Function

      Overrides Sub Close()
         If me._handle <> 0 Then
            FtpWinInetApi.CloseHandle(me._handle)
            me._handle = 0
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

   ' Streams into a remote FTP file opened with FtpOpenFileA(GENERIC_WRITE).
   Class FtpWinInetSink
      Inherits FtpByteSink

      Private _handle As Long
      Private _remotePath As String
      Private _codePage As Long

      Sub New(pHandle As Long, pRemotePath As String, pCodePage As Long)
         MyBase.New()
         me._handle = pHandle
         me._remotePath = pRemotePath
         me._codePage = pCodePage
      End Sub

      Overrides Sub WriteFrom(pBuffer As FtpBuffer, pCount As Long)
         Dim offset As Long = 0
         Dim written As Long = 0
         Dim errCode As Long = 0
         Dim ok As Boolean = False
         Dim resp As String = ""
         Dim kind As FtpErrorKind = Null
         Dim detail As String = ""
         While offset < pCount
            ok = FtpWinInetApi.WriteBytes(me._handle, pBuffer.Pointer() + offset, pCount - offset, written, errCode)
            If (Not ok) Or (written <= 0) Then
               resp = FtpWinInetApi.LastServerResponse(me._codePage)
               kind = FtpWinInetErrorMapper.MapError(errCode, resp, "Write")
               detail = FtpWinInetErrorMapper.BuildDetail(errCode, resp, "Write")
               Throw New FtpException(kind, "Write", me._remotePath, detail, CStr(errCode), resp)
            End If
            offset = offset + written
         End While
      End Sub

      Overrides Sub Close()
         If me._handle <> 0 Then
            FtpWinInetApi.CloseHandle(me._handle)
            me._handle = 0
         End If
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
