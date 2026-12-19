Imports mod_tobject
Imports ftp_buffer

' Low-level WinINet and time helpers isolated inside the WinINet engine folder.
' Every wrapper captures GetLastError immediately after the native call, before freeing buffers.
Namespace ftp_wininet_api

   Private Structure TWinInetFileTime
      Low As Long
      High As Long
   End Structure

   Private Structure TWinInetSystemTime
      wYear As Word
      wMonth As Word
      wDayOfWeek As Word
      wDay As Word
      wHour As Word
      wMinute As Word
      wSecond As Word
      wMilliseconds As Word
   End Structure

   Private Declare Function _InternetOpen Lib "wininet.dll" Alias "InternetOpenA" (ByVal pAgent As Long, ByVal pAccessType As Long, ByVal pProxy As Long, ByVal pProxyBypass As Long, ByVal pFlags As Long) As Long
   Private Declare Function _InternetConnect Lib "wininet.dll" Alias "InternetConnectA" (ByVal hInternet As Long, ByVal pHost As Long, ByVal pPort As Long, ByVal pUser As Long, ByVal pPass As Long, ByVal pService As Long, ByVal pFlags As Long, ByVal pContext As Long) As Long
   Private Declare Function _InternetCloseHandle Lib "wininet.dll" Alias "InternetCloseHandle" (ByVal hHandle As Long) As Long
   Private Declare Function _InternetSetOptionLong Lib "wininet.dll" Alias "InternetSetOptionA" (ByVal hInternet As Long, ByVal pOption As Long, ByRef pValue As Long, ByVal pLen As Long) As Long
   Private Declare Function _FtpGetCurrentDirectory Lib "wininet.dll" Alias "FtpGetCurrentDirectoryA" (ByVal hConn As Long, ByVal pBuffer As Long, ByRef pLen As Long) As Long
   Private Declare Function _FtpSetCurrentDirectory Lib "wininet.dll" Alias "FtpSetCurrentDirectoryA" (ByVal hConn As Long, ByVal pPath As Long) As Long
   Private Declare Function _FtpCreateDirectory Lib "wininet.dll" Alias "FtpCreateDirectoryA" (ByVal hConn As Long, ByVal pPath As Long) As Long
   Private Declare Function _FtpRemoveDirectory Lib "wininet.dll" Alias "FtpRemoveDirectoryA" (ByVal hConn As Long, ByVal pPath As Long) As Long
   Private Declare Function _FtpDeleteFile Lib "wininet.dll" Alias "FtpDeleteFileA" (ByVal hConn As Long, ByVal pPath As Long) As Long
   Private Declare Function _FtpRenameFile Lib "wininet.dll" Alias "FtpRenameFileA" (ByVal hConn As Long, ByVal pFrom As Long, ByVal pTo As Long) As Long
   Private Declare Function _FtpFindFirstFile Lib "wininet.dll" Alias "FtpFindFirstFileA" (ByVal hConn As Long, ByVal pSearch As Long, ByVal pFindData As Long, ByVal pFlags As Long, ByVal pContext As Long) As Long
   Private Declare Function _InternetFindNextFile Lib "wininet.dll" Alias "InternetFindNextFileA" (ByVal hFind As Long, ByVal pFindData As Long) As Long
   Private Declare Function _FtpOpenFile Lib "wininet.dll" Alias "FtpOpenFileA" (ByVal hConn As Long, ByVal pPath As Long, ByVal pAccess As Long, ByVal pFlags As Long, ByVal pContext As Long) As Long
   Private Declare Function _FtpCommand Lib "wininet.dll" Alias "FtpCommandA" (ByVal hConn As Long, ByVal pExpectData As Long, ByVal pFlags As Long, ByVal pCommand As Long, ByVal pContext As Long, ByVal pOutHandle As Long) As Long
   Private Declare Function _InternetReadFile Lib "wininet.dll" Alias "InternetReadFile" (ByVal hFile As Long, ByVal pBuffer As Long, ByVal pToRead As Long, ByRef pRead As Long) As Long
   Private Declare Function _InternetWriteFile Lib "wininet.dll" Alias "InternetWriteFile" (ByVal hFile As Long, ByVal pBuffer As Long, ByVal pToWrite As Long, ByRef pWritten As Long) As Long
   Private Declare Function _InternetGetLastResponseInfo Lib "wininet.dll" Alias "InternetGetLastResponseInfoA" (ByRef pError As Long, ByVal pBuffer As Long, ByRef pLen As Long) As Long

   Private Declare Function _GetLastError Lib "kernel32.dll" Alias "GetLastError" () As Long
   Private Declare Sub _CopyToFileTime Lib "kernel32.dll" Alias "RtlMoveMemory" (ByRef pDest As TWinInetFileTime, ByVal pSrc As Long, ByVal pLen As Long)
   Private Declare Sub _CopyFromFileTime Lib "kernel32.dll" Alias "RtlMoveMemory" (ByVal pDest As Long, ByRef pSrc As TWinInetFileTime, ByVal pLen As Long)
   Private Declare Function _FileTimeToLocalFileTime Lib "kernel32.dll" Alias "FileTimeToLocalFileTime" (ByRef pUtc As TWinInetFileTime, ByRef pLocal As TWinInetFileTime) As Long
   Private Declare Function _FileTimeToSystemTime Lib "kernel32.dll" Alias "FileTimeToSystemTime" (ByRef pTime As TWinInetFileTime, ByRef pSystem As TWinInetSystemTime) As Long
   Private Declare Function _SystemTimeToFileTime Lib "kernel32.dll" Alias "SystemTimeToFileTime" (ByRef pSystem As TWinInetSystemTime, ByRef pTime As TWinInetFileTime) As Long
   Private Declare Function _LocalFileTimeToFileTime Lib "kernel32.dll" Alias "LocalFileTimeToFileTime" (ByRef pLocal As TWinInetFileTime, ByRef pUtc As TWinInetFileTime) As Long

   Class FtpWinInetApi
      Inherits TTObject

      Shared Function OpenInternet(pAgent As String, pAccessType As Long, pCodePage As Long, ByRef pError As Long) As Long
         Dim agentBuf As FtpBuffer = FtpBuffer.FromText(pAgent, pCodePage)
         Dim handle As Long = _InternetOpen(agentBuf.Pointer(), pAccessType, 0, 0, 0)
         pError = 0
         If handle = 0 Then
            pError = _GetLastError()
         End If
         agentBuf.Free()
         OpenInternet = handle
      End Function

      Shared Function ConnectFtp(pNetHandle As Long, pHost As String, pPort As Long, pUser As String, pPassword As String, pService As Long, pFlags As Long, pCodePage As Long, ByRef pError As Long) As Long
         Dim hostBuf As FtpBuffer = FtpBuffer.FromText(pHost, pCodePage)
         Dim userBuf As FtpBuffer = FtpBuffer.FromText(pUser, pCodePage)
         Dim passBuf As FtpBuffer = FtpBuffer.FromText(pPassword, pCodePage)
         Dim userPtr As Long = 0
         Dim passPtr As Long = 0
         If pUser <> "" Then
            userPtr = userBuf.Pointer()
         End If
         If (pUser <> "") Or (pPassword <> "") Then
            passPtr = passBuf.Pointer()
         End If
         Dim handle As Long = _InternetConnect(pNetHandle, hostBuf.Pointer(), pPort, userPtr, passPtr, pService, pFlags, 0)
         pError = 0
         If handle = 0 Then
            pError = _GetLastError()
         End If
         passBuf.Free()
         userBuf.Free()
         hostBuf.Free()
         ConnectFtp = handle
      End Function

      Shared Sub CloseHandle(pHandle As Long)
         If pHandle <> 0 Then
            _InternetCloseHandle(pHandle)
         End If
      End Sub

      Shared Function SetTimeoutOption(pHandle As Long, pOption As Long, pTimeoutMs As Long) As Boolean
         Dim value As Long = pTimeoutMs
         Dim rc As Long = _InternetSetOptionLong(pHandle, pOption, value, 4)
         SetTimeoutOption = (rc <> 0)
      End Function

      Shared Function ReadCurrentDirectory(pConnHandle As Long, pCodePage As Long, ByRef pPath As String, ByRef pError As Long) As Boolean
         Dim cap As Long = 2048
         Dim buf As New FtpBuffer(cap)
         Dim bufLen As Long = cap - 1
         Dim rc As Long = _FtpGetCurrentDirectory(pConnHandle, buf.Pointer(), bufLen)
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
            If bufLen > cap Then
               buf.EnsureCapacity(bufLen + 2)
               rc = _FtpGetCurrentDirectory(pConnHandle, buf.Pointer(), bufLen)
               pError = 0
               If rc = 0 Then
                  pError = _GetLastError()
               End If
            End If
         End If
         If rc <> 0 Then
            pPath = buf.TextAt(0, bufLen, pCodePage)
         Else
            pPath = ""
         End If
         buf.Free()
         ReadCurrentDirectory = (rc <> 0)
      End Function

      Shared Function ChangeCurrentDirectory(pConnHandle As Long, pPath As String, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim pathBuf As FtpBuffer = FtpBuffer.FromText(pPath, pCodePage)
         Dim rc As Long = _FtpSetCurrentDirectory(pConnHandle, pathBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         pathBuf.Free()
         ChangeCurrentDirectory = (rc <> 0)
      End Function

      Shared Function MakeRemoteDirectory(pConnHandle As Long, pPath As String, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim pathBuf As FtpBuffer = FtpBuffer.FromText(pPath, pCodePage)
         Dim rc As Long = _FtpCreateDirectory(pConnHandle, pathBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         pathBuf.Free()
         MakeRemoteDirectory = (rc <> 0)
      End Function

      Shared Function RemoveRemoteDirectory(pConnHandle As Long, pPath As String, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim pathBuf As FtpBuffer = FtpBuffer.FromText(pPath, pCodePage)
         Dim rc As Long = _FtpRemoveDirectory(pConnHandle, pathBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         pathBuf.Free()
         RemoveRemoteDirectory = (rc <> 0)
      End Function

      Shared Function DeleteRemoteFile(pConnHandle As Long, pPath As String, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim pathBuf As FtpBuffer = FtpBuffer.FromText(pPath, pCodePage)
         Dim rc As Long = _FtpDeleteFile(pConnHandle, pathBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         pathBuf.Free()
         DeleteRemoteFile = (rc <> 0)
      End Function

      Shared Function RenameRemoteFile(pConnHandle As Long, pFrom As String, pTo As String, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim fromBuf As FtpBuffer = FtpBuffer.FromText(pFrom, pCodePage)
         Dim toBuf As FtpBuffer = FtpBuffer.FromText(pTo, pCodePage)
         Dim rc As Long = _FtpRenameFile(pConnHandle, fromBuf.Pointer(), toBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         toBuf.Free()
         fromBuf.Free()
         RenameRemoteFile = (rc <> 0)
      End Function

      Shared Function FindFirst(pConnHandle As Long, pSearch As String, pFindBuf As FtpBuffer, pFlags As Long, pCodePage As Long, ByRef pError As Long) As Long
         Dim searchBuf As FtpBuffer = FtpBuffer.FromText(pSearch, pCodePage)
         Dim searchPtr As Long = 0
         If pSearch <> "" Then
            searchPtr = searchBuf.Pointer()
         End If
         Dim handle As Long = _FtpFindFirstFile(pConnHandle, searchPtr, pFindBuf.Pointer(), pFlags, 0)
         pError = 0
         If handle = 0 Then
            pError = _GetLastError()
         End If
         searchBuf.Free()
         FindFirst = handle
      End Function

      Shared Function FindNext(pFindHandle As Long, pFindBuf As FtpBuffer, ByRef pError As Long) As Boolean
         Dim rc As Long = _InternetFindNextFile(pFindHandle, pFindBuf.Pointer())
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         FindNext = (rc <> 0)
      End Function

      Shared Function OpenRemoteFile(pConnHandle As Long, pPath As String, pAccess As Long, pFlags As Long, pCodePage As Long, ByRef pError As Long) As Long
         Dim pathBuf As FtpBuffer = FtpBuffer.FromText(pPath, pCodePage)
         Dim handle As Long = _FtpOpenFile(pConnHandle, pathBuf.Pointer(), pAccess, pFlags, 0)
         pError = 0
         If handle = 0 Then
            pError = _GetLastError()
         End If
         pathBuf.Free()
         OpenRemoteFile = handle
      End Function

      Shared Function SendCommand(pConnHandle As Long, pCommand As String, pFlags As Long, pCodePage As Long, ByRef pError As Long) As Boolean
         Dim cmdBuf As FtpBuffer = FtpBuffer.FromText(pCommand, pCodePage)
         Dim rc As Long = _FtpCommand(pConnHandle, 0, pFlags, cmdBuf.Pointer(), 0, 0)
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         cmdBuf.Free()
         SendCommand = (rc <> 0)
      End Function

      Shared Function ReadBytes(pFileHandle As Long, pPtr As Long, pToRead As Long, ByRef pRead As Long, ByRef pError As Long) As Boolean
         pRead = 0
         Dim rc As Long = _InternetReadFile(pFileHandle, pPtr, pToRead, pRead)
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         ReadBytes = (rc <> 0)
      End Function

      Shared Function WriteBytes(pFileHandle As Long, pPtr As Long, pToWrite As Long, ByRef pWritten As Long, ByRef pError As Long) As Boolean
         pWritten = 0
         Dim rc As Long = _InternetWriteFile(pFileHandle, pPtr, pToWrite, pWritten)
         pError = 0
         If rc = 0 Then
            pError = _GetLastError()
         End If
         WriteBytes = (rc <> 0)
      End Function

      Shared Function LastServerResponse(pCodePage As Long) As String
         Dim extErr As Long = 0
         Dim cap As Long = 4096
         Dim buf As New FtpBuffer(cap)
         Dim bufLen As Long = cap - 1
         Dim rc As Long = _InternetGetLastResponseInfo(extErr, buf.Pointer(), bufLen)
         If (rc = 0) And (bufLen >= cap) Then
            buf.EnsureCapacity(bufLen + 2)
            rc = _InternetGetLastResponseInfo(extErr, buf.Pointer(), bufLen)
         End If
         Dim response As String = ""
         If (rc <> 0) And (bufLen > 0) Then
            response = buf.TextAt(0, bufLen, pCodePage)
            If response = "" Then
               response = buf.TextAt(0, bufLen, FtpBuffer.AnsiCodePage())
            End If
         End If
         buf.Free()
         LastServerResponse = Trim(response)
      End Function

      ' Converts an 8-byte UTC FILETIME at pSrcPtr into a local TDateTime. False when unset or invalid.
      Shared Function FileTimeToDateTime(pSrcPtr As Long, ByRef pResult As TDateTime) As Boolean
         Dim utc As TWinInetFileTime
         Dim localFt As TWinInetFileTime
         Dim sys As TWinInetSystemTime
         Dim stamp As TDateTime = 0
         Dim ok As Boolean = False
         _CopyToFileTime(utc, pSrcPtr, 8)
         If (utc.Low = 0) And (utc.High = 0) Then
            pResult = 0
            FileTimeToDateTime = False
            Exit Function
         End If
         If _FileTimeToLocalFileTime(utc, localFt) <> 0 Then
            If _FileTimeToSystemTime(localFt, sys) <> 0 Then
               If (sys.wYear >= 1970) And (sys.wYear <= 9999) And (sys.wMonth >= 1) And (sys.wMonth <= 12) And (sys.wDay >= 1) And (sys.wDay <= 31) Then
                  Try
                     stamp = stamp.EncodeDateTime(sys.wYear, sys.wMonth, sys.wDay, sys.wHour, sys.wMinute, sys.wSecond, sys.wMilliseconds)
                     ok = True
                  Catch ex As Exception
                     ok = False
                  End Try
               End If
            End If
         End If
         If ok Then
            pResult = stamp
         Else
            pResult = 0
         End If
         FileTimeToDateTime = ok
      End Function

      ' Writes a local calendar timestamp as an 8-byte UTC FILETIME at pDestPtr (for tests).
      Shared Sub WriteDateTimeAsFileTime(pDestPtr As Long, pYear As Integer, pMonth As Integer, pDay As Integer, pHour As Integer, pMinute As Integer, pSecond As Integer)
         Dim sys As TWinInetSystemTime
         Dim localFt As TWinInetFileTime
         Dim utc As TWinInetFileTime
         sys.wYear = pYear
         sys.wMonth = pMonth
         sys.wDayOfWeek = 0
         sys.wDay = pDay
         sys.wHour = pHour
         sys.wMinute = pMinute
         sys.wSecond = pSecond
         sys.wMilliseconds = 0
         If _SystemTimeToFileTime(sys, localFt) <> 0 Then
            If _LocalFileTimeToFileTime(localFt, utc) <> 0 Then
               _CopyFromFileTime(pDestPtr, utc, 8)
            End If
         End If
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
