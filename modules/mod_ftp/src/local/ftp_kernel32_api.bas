Imports mod_tobject

' Core Win32 surface shared by every engine-agnostic unit (memory, text codecs, local files, ticks).
' Pointers are passed as ByVal Long: AnsiString is not binary safe across Declare calls.
Namespace ftp_kernel32_api

   Private Const HEAP_ZERO_MEMORY = 8
   Private Const GENERIC_WRITE = 1073741824
   Private Const FILE_SHARE_READ = 1
   Private Const CREATE_ALWAYS = 2
   Private Const OPEN_EXISTING = 3
   Private Const OPEN_ALWAYS = 4
   Private Const FILE_BEGIN = 0
   Private Const FILE_END = 2
   Private Const FILE_ATTRIBUTE_NORMAL = 128
   Private Const FILE_ATTRIBUTE_DIRECTORY = 16
   Private Const FIND_DATAW_BYTES = 600
   Private Const FIND_DATAW_NAME_OFFSET = 44
   Private Const CP_UTF8 = 65001
   Private Const INVALID_HANDLE_VALUE = -1

   Private Declare Function _GetProcessHeap Lib "kernel32.dll" Alias "GetProcessHeap" () As Long
   Private Declare Function _HeapAlloc Lib "kernel32.dll" Alias "HeapAlloc" (ByVal pHeap As Long, ByVal pFlags As Long, ByVal pBytes As Long) As Long
   Private Declare Function _HeapReAlloc Lib "kernel32.dll" Alias "HeapReAlloc" (ByVal pHeap As Long, ByVal pFlags As Long, ByVal pMem As Long, ByVal pBytes As Long) As Long
   Private Declare Function _HeapFree Lib "kernel32.dll" Alias "HeapFree" (ByVal pHeap As Long, ByVal pFlags As Long, ByVal pMem As Long) As Long
   Private Declare Sub _CopyMemory Lib "kernel32.dll" Alias "RtlMoveMemory" (ByVal pDest As Long, ByVal pSrc As Long, ByVal pLen As Long)
   Private Declare Sub _CopyToLong Lib "kernel32.dll" Alias "RtlMoveMemory" (ByRef pDest As Long, ByVal pSrc As Long, ByVal pLen As Long)
   Private Declare Sub _CopyFromLong Lib "kernel32.dll" Alias "RtlMoveMemory" (ByVal pDest As Long, ByRef pSrc As Long, ByVal pLen As Long)
   Private Declare Function _CompareMemory Lib "ntdll.dll" Alias "RtlCompareMemory" (ByVal pLeft As Long, ByVal pRight As Long, ByVal pLen As Long) As Long
   Private Declare Function _WideToMulti Lib "kernel32.dll" Alias "WideCharToMultiByte" (ByVal pCodePage As Long, ByVal pFlags As Long, ByVal pWide As String, ByVal pWideLen As Long, ByVal pOut As Long, ByVal pOutLen As Long, ByVal pDefault As Long, ByVal pUsedDefault As Long) As Long
   Private Declare Function _WidePtrToMulti Lib "kernel32.dll" Alias "WideCharToMultiByte" (ByVal pCodePage As Long, ByVal pFlags As Long, ByVal pWidePtr As Long, ByVal pWideLen As Long, ByVal pOut As Long, ByVal pOutLen As Long, ByVal pDefault As Long, ByVal pUsedDefault As Long) As Long
   Private Declare Function _MultiToWide Lib "kernel32.dll" Alias "MultiByteToWideChar" (ByVal pCodePage As Long, ByVal pFlags As Long, ByVal pBytes As Long, ByVal pBytesLen As Long, ByVal pOut As String, ByVal pOutLen As Long) As Long
   Private Declare Function _CreateFile Lib "kernel32.dll" Alias "CreateFileW" (ByVal pName As String, ByVal pAccess As Long, ByVal pShare As Long, ByVal pSec As Long, ByVal pDisp As Long, ByVal pFlags As Long, ByVal pTemplate As Long) As Long
   Private Declare Function _ReadFile Lib "kernel32.dll" Alias "ReadFile" (ByVal hFile As Long, ByVal pBuffer As Long, ByVal pLen As Long, ByRef pRead As Long, ByVal pOverlapped As Long) As Long
   Private Declare Function _WriteFile Lib "kernel32.dll" Alias "WriteFile" (ByVal hFile As Long, ByVal pBuffer As Long, ByVal pLen As Long, ByRef pWritten As Long, ByVal pOverlapped As Long) As Long
   Private Declare Function _CloseHandle Lib "kernel32.dll" Alias "CloseHandle" (ByVal hHandle As Long) As Long
   Private Declare Function _GetFileSize Lib "kernel32.dll" Alias "GetFileSize" (ByVal hFile As Long, ByRef pHigh As Long) As Long
   Private Declare Function _DeleteFile Lib "kernel32.dll" Alias "DeleteFileW" (ByVal pName As String) As Long
   Private Declare Function _Win32FindFirst Lib "kernel32.dll" Alias "FindFirstFileW" (ByVal pPattern As String, ByVal pFindData As Long) As Long
   Private Declare Function _Win32FindNext Lib "kernel32.dll" Alias "FindNextFileW" (ByVal hFind As Long, ByVal pFindData As Long) As Long
   Private Declare Function _Win32FindClose Lib "kernel32.dll" Alias "FindClose" (ByVal hFind As Long) As Long
   Private Declare Function _SetFilePointer Lib "kernel32.dll" Alias "SetFilePointer" (ByVal hFile As Long, ByVal pLow As Long, ByRef pHigh As Long, ByVal pMethod As Long) As Long
   Private Declare Function _GetLastError Lib "kernel32.dll" Alias "GetLastError" () As Long
   Private Declare Sub _SetLastError Lib "kernel32.dll" Alias "SetLastError" (ByVal pCode As Long)
   Private Declare Function _GetTickCount Lib "kernel32.dll" Alias "GetTickCount" () As Long
   Private Declare Sub _SleepMs Lib "kernel32.dll" Alias "Sleep" (ByVal pMs As Long)

   Class FtpKernel32
      Inherits TTObject

      Shared Function Alloc(pBytes As Long) As Long
         Dim size As Long = pBytes
         If size < 1 Then
            size = 1
         End If
         Dim ptr As Long = _HeapAlloc(_GetProcessHeap(), HEAP_ZERO_MEMORY, size)
         Alloc = ptr
      End Function

      Shared Function Realloc(pPtr As Long, pBytes As Long) As Long
         If pPtr = 0 Then
            Realloc = FtpKernel32.Alloc(pBytes)
            Exit Function
         End If
         Dim ptr As Long = _HeapReAlloc(_GetProcessHeap(), HEAP_ZERO_MEMORY, pPtr, pBytes)
         Realloc = ptr
      End Function

      Shared Sub Release(pPtr As Long)
         If pPtr <> 0 Then
            _HeapFree(_GetProcessHeap(), 0, pPtr)
         End If
      End Sub

      Shared Sub Copy(pDest As Long, pSrc As Long, pBytes As Long)
         If (pBytes > 0) And (pDest <> 0) And (pSrc <> 0) Then
            _CopyMemory(pDest, pSrc, pBytes)
         End If
      End Sub

      Shared Function ReadLong(pPtr As Long) As Long
         Dim value As Long = 0
         _CopyToLong(value, pPtr, 4)
         ReadLong = value
      End Function

      Shared Sub WriteLong(pPtr As Long, pValue As Long)
         Dim value As Long = pValue
         _CopyFromLong(pPtr, value, 4)
      End Sub

      Shared Function ReadByte(pPtr As Long) As Long
         Dim value As Long = 0
         _CopyToLong(value, pPtr, 1)
         ReadByte = value And 255
      End Function

      Shared Sub WriteByte(pPtr As Long, pValue As Long)
         Dim value As Long = pValue And 255
         _CopyFromLong(pPtr, value, 1)
      End Sub

      Shared Function SameBytes(pLeft As Long, pRight As Long, pBytes As Long) As Boolean
         If pBytes <= 0 Then
            SameBytes = True
            Exit Function
         End If
         Dim matched As Long = _CompareMemory(pLeft, pRight, pBytes)
         SameBytes = (matched = pBytes)
      End Function

      Shared Function EncodedLength(pText As String, pCodePage As Long) As Long
         If Len(pText) = 0 Then
            EncodedLength = 0
            Exit Function
         End If
         Dim needed As Long = _WideToMulti(pCodePage, 0, pText, Len(pText), 0, 0, 0, 0)
         EncodedLength = needed
      End Function

      Shared Function EncodeText(pText As String, pCodePage As Long, pDest As Long, pDestBytes As Long) As Long
         If (Len(pText) = 0) Or (pDestBytes <= 0) Then
            EncodeText = 0
            Exit Function
         End If
         Dim written As Long = _WideToMulti(pCodePage, 0, pText, Len(pText), pDest, pDestBytes, 0, 0)
         EncodeText = written
      End Function

      Shared Function DecodeText(pPtr As Long, pBytes As Long, pCodePage As Long) As String
         If (pBytes <= 0) Or (pPtr = 0) Then
            DecodeText = ""
            Exit Function
         End If
         Dim outText As String = Space(CInt(pBytes) + 1)
         Dim chars As Long = _MultiToWide(pCodePage, 0, pPtr, pBytes, outText, pBytes + 1)
         If chars <= 0 Then
            DecodeText = ""
            Exit Function
         End If
         DecodeText = Left(outText, CInt(chars))
      End Function

      Shared Function InvalidHandle() As Long
         InvalidHandle = INVALID_HANDLE_VALUE
      End Function

      Shared Function OpenFileRead(pPath As String) As Long
         Dim genericRead As Long = -2147483647 - 1
         Dim handle As Long = _CreateFile(pPath, genericRead, FILE_SHARE_READ, 0, OPEN_EXISTING, FILE_ATTRIBUTE_NORMAL, 0)
         OpenFileRead = handle
      End Function

      Shared Function OpenFileWrite(pPath As String) As Long
         Dim handle As Long = _CreateFile(pPath, GENERIC_WRITE, FILE_SHARE_READ, 0, CREATE_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0)
         OpenFileWrite = handle
      End Function

      ' Opens (or creates) the file for writing without truncating it; position stays at 0.
      Shared Function OpenFileAppend(pPath As String) As Long
         Dim handle As Long = _CreateFile(pPath, GENERIC_WRITE, FILE_SHARE_READ, 0, OPEN_ALWAYS, FILE_ATTRIBUTE_NORMAL, 0)
         OpenFileAppend = handle
      End Function

      ' Moves the file pointer to the absolute position pHigh:pLow (64-bit split in two 32-bit halves).
      Shared Function SeekFile(pHandle As Long, pHigh As Long, pLow As Long) As Boolean
         Dim high As Long = pHigh
         _SetLastError(0)
         Dim low As Long = _SetFilePointer(pHandle, pLow, high, FILE_BEGIN)
         If low = INVALID_HANDLE_VALUE Then
            SeekFile = (_GetLastError() = 0)
            Exit Function
         End If
         SeekFile = True
      End Function

      ' Moves the file pointer to the end of the file.
      Shared Function SeekFileEnd(pHandle As Long) As Boolean
         Dim high As Long = 0
         _SetLastError(0)
         Dim low As Long = _SetFilePointer(pHandle, 0, high, FILE_END)
         If low = INVALID_HANDLE_VALUE Then
            SeekFileEnd = (_GetLastError() = 0)
            Exit Function
         End If
         SeekFileEnd = True
      End Function

      ' Bytes read (0 = end of file) or -1 on failure.
      Shared Function ReadFile(pHandle As Long, pBuffer As Long, pBytes As Long) As Long
         Dim got As Long = 0
         Dim ok As Long = _ReadFile(pHandle, pBuffer, pBytes, got, 0)
         If ok = 0 Then
            ReadFile = -1
            Exit Function
         End If
         ReadFile = got
      End Function

      Shared Function WriteFile(pHandle As Long, pBuffer As Long, pBytes As Long) As Boolean
         Dim written As Long = 0
         If pBytes <= 0 Then
            WriteFile = True
            Exit Function
         End If
         Dim ok As Long = _WriteFile(pHandle, pBuffer, pBytes, written, 0)
         If ok = 0 Then
            WriteFile = False
            Exit Function
         End If
         WriteFile = (written = pBytes)
      End Function

      Shared Sub CloseFile(pHandle As Long)
         If (pHandle <> 0) And (pHandle <> INVALID_HANDLE_VALUE) Then
            _CloseHandle(pHandle)
         End If
      End Sub

      Shared Function FileSizeParts(pHandle As Long, ByRef pHigh As Long) As Long
         Dim high As Long = 0
         Dim low As Long = _GetFileSize(pHandle, high)
         pHigh = high
         FileSizeParts = low
      End Function

      Shared Function DeleteFile(pPath As String) As Boolean
         Dim ok As Long = _DeleteFile(pPath)
         DeleteFile = (ok <> 0)
      End Function

      Shared Function DirFindSize() As Long
         DirFindSize = FIND_DATAW_BYTES
      End Function

      Shared Function OpenDirFind(pPattern As String, pFindData As Long) As Long
         Dim handle As Long = _Win32FindFirst(pPattern, pFindData)
         OpenDirFind = handle
      End Function

      Shared Function NextDirFind(pHandle As Long, pFindData As Long) As Boolean
         Dim ok As Long = _Win32FindNext(pHandle, pFindData)
         NextDirFind = (ok <> 0)
      End Function

      Shared Sub CloseDirFind(pHandle As Long)
         If (pHandle <> 0) And (pHandle <> INVALID_HANDLE_VALUE) Then
            _Win32FindClose(pHandle)
         End If
      End Sub

      Shared Function DirFindIsFolder(pFindData As Long) As Boolean
         If pFindData = 0 Then
            DirFindIsFolder = False
            Exit Function
         End If
         Dim attrs As Long = FtpKernel32.ReadLong(pFindData)
         DirFindIsFolder = ((attrs And FILE_ATTRIBUTE_DIRECTORY) <> 0)
      End Function

      Shared Function DirFindName(pFindData As Long) As String
         If pFindData = 0 Then
            DirFindName = ""
            Exit Function
         End If
         Dim namePtr As Long = pFindData + FIND_DATAW_NAME_OFFSET
         Dim needed As Long = _WidePtrToMulti(CP_UTF8, 0, namePtr, -1, 0, 0, 0, 0)
         If needed <= 1 Then
            DirFindName = ""
            Exit Function
         End If
         Dim utf8Ptr As Long = FtpKernel32.Alloc(needed)
         _WidePtrToMulti(CP_UTF8, 0, namePtr, -1, utf8Ptr, needed, 0, 0)
         Dim decoded As String = FtpKernel32.DecodeText(utf8Ptr, needed - 1, CP_UTF8)
         FtpKernel32.Release(utf8Ptr)
         DirFindName = decoded
      End Function

      Shared Function LastError() As Long
         Dim code As Long = _GetLastError()
         LastError = code
      End Function

      Shared Function TickCount() As Long
         Dim ticks As Long = _GetTickCount()
         TickCount = ticks
      End Function

      Shared Sub SleepMs(pMs As Long)
         If pMs > 0 Then
            _SleepMs(pMs)
         End If
      End Sub

      Overrides Sub Dispose()
      End Sub

      Sub Free()
         MyBase.Free()
      End Sub

   End Class

End Namespace
